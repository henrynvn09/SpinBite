"""High-performance bulk update for dishes table in PostgreSQL.
Optimized for 384k records:
1. Temporarily drops HNSW vector index to avoid tuple re-indexing thrashing.
2. Stages data via COPY TSV into temporary table with ANALYZE.
3. Updates invalid rows (nullify name/price/desc, quarantine = TRUE).
4. Updates valid rows (diff-only update to avoid unnecessary tuple rewrites).
5. Rebuilds HNSW vector index in parallel using maintenance_work_mem = 2GB.
"""
import io
import json
import os
import sys
import time
import psycopg2

DB_URL = os.environ.get(
    "DATABASE_URL",
    "postgresql://crawl:crawl_password@localhost:5433/crawl_menu",
)
from pathlib import Path
REPO_ROOT = Path(__file__).resolve().parents[1]
CLEANED_JSONL = str(REPO_ROOT / "data" / "cleaned_dishes_all.jsonl")

def run_bulk_update():
    if not os.path.exists(CLEANED_JSONL):
        print(f"Error: {CLEANED_JSONL} not found.")
        sys.exit(1)

    overall_start = time.time()
    print("[*] Connecting to PostgreSQL...")
    conn = psycopg2.connect(DB_URL)
    conn.autocommit = True
    cur = conn.cursor()

    # Step 1: Temporarily drop HNSW index to prevent write amplification
    print("[*] Dropping HNSW index temporarily for high-speed tuple update...")
    t0 = time.time()
    cur.execute("DROP INDEX IF EXISTS idx_dishes_embedding_hnsw;")
    print(f"    Index dropped in {time.time() - t0:.2f}s.")

    # Begin transaction for updates
    conn.autocommit = False

    # Step 2: Set memory performance parameters
    cur.execute("SET work_mem = '256MB';")

    # Step 3: Create temporary staging table
    print("[*] Creating temporary staging table...")
    cur.execute("""
        CREATE TEMP TABLE staging_dishes (
            dish_id UUID PRIMARY KEY,
            dish_name TEXT,
            canonical_dish TEXT,
            price DOUBLE PRECISION,
            description TEXT,
            is_valid BOOLEAN
        ) ON COMMIT DROP;
    """)

    # Step 4: Stream data from cleaned JSONL via COPY
    print("[*] Streaming 384k rows into staging table...")
    t0 = time.time()
    buffer = io.StringIO()
    row_count = 0

    def clean_str(val):
        if val is None:
            return "\\N"
        return str(val).replace("\\", "\\\\").replace("\t", " ").replace("\n", " ").replace("\r", " ").replace("\0", "")

    with open(CLEANED_JSONL, "r", encoding="utf-8") as f:
        for line in f:
            if not line.strip():
                continue
            rec = json.loads(line)
            dish_id = rec.get("dish_id", "")
            is_valid = rec.get("is_valid", False)

            name_val = clean_str(rec.get("dish_name")) if is_valid else "\\N"
            canonical_val = clean_str(rec.get("canonical_dish")) if is_valid else "\\N"
            desc_val = clean_str(rec.get("description")) if is_valid else "\\N"
            price_val = str(rec.get("price")) if is_valid and rec.get("price") is not None else "\\N"
            valid_val = "t" if is_valid else "f"

            buffer.write(f"{dish_id}\t{name_val}\t{canonical_val}\t{price_val}\t{desc_val}\t{valid_val}\n")
            row_count += 1

            if row_count % 50000 == 0:
                buffer.seek(0)
                cur.copy_from(buffer, "staging_dishes", null="\\N")
                buffer = io.StringIO()
                print(f"    Staged {row_count} rows...")

    if buffer.tell() > 0:
        buffer.seek(0)
        cur.copy_from(buffer, "staging_dishes", null="\\N")
        buffer = io.StringIO()
        print(f"    Staged all {row_count} rows in {time.time() - t0:.2f}s.")

    print("[*] Analyzing staging table...")
    cur.execute("ANALYZE staging_dishes;")

    # Step 5: Update invalid rows (nullify & quarantine)
    print("[*] Executing update for invalid noise rows (nullify & quarantine)...")
    t0 = time.time()
    cur.execute("""
        UPDATE dishes d
        SET name = NULL,
            canonical_dish = NULL,
            description = NULL,
            base_price = NULL,
            is_quarantined = TRUE,
            quarantine_reason = 'LLM_NOISE'
        FROM staging_dishes s
        WHERE d.id = s.dish_id AND s.is_valid = FALSE;
    """)
    nullified_count = cur.rowcount
    print(f"    Invalid rows updated: {nullified_count} in {time.time() - t0:.2f}s.")

    # Step 6: Update valid rows (diff-only update)
    print("[*] Executing diff-only update for valid culinary items...")
    t0 = time.time()
    cur.execute("""
        UPDATE dishes d
        SET name = s.dish_name,
            canonical_dish = s.canonical_dish,
            description = s.description,
            base_price = COALESCE(s.price, d.base_price),
            is_quarantined = FALSE,
            quarantine_reason = NULL
        FROM staging_dishes s
        WHERE d.id = s.dish_id 
          AND s.is_valid = TRUE
          AND (
              d.name IS DISTINCT FROM s.dish_name
              OR d.canonical_dish IS DISTINCT FROM s.canonical_dish
              OR d.description IS DISTINCT FROM s.description
              OR d.base_price IS DISTINCT FROM COALESCE(s.price, d.base_price)
              OR d.is_quarantined IS DISTINCT FROM FALSE
              OR d.quarantine_reason IS NOT NULL
          );
    """)
    valid_count = cur.rowcount
    print(f"    Valid rows updated: {valid_count} in {time.time() - t0:.2f}s.")

    # Commit update transaction
    print("[*] Committing update transaction...")
    conn.commit()
    conn.autocommit = True

    # Step 7: Rebuild HNSW vector index
    print("[*] Rebuilding HNSW vector index (idx_dishes_embedding_hnsw)...")
    t0 = time.time()
    cur.execute("SET maintenance_work_mem = '2GB';")
    cur.execute("SET max_parallel_maintenance_workers = 4;")
    cur.execute("""
        CREATE INDEX idx_dishes_embedding_hnsw 
        ON dishes USING hnsw (embedding vector_cosine_ops) 
        WITH (m = 16, ef_construction = 64);
    """)
    print(f"    HNSW index rebuilt in {time.time() - t0:.2f}s.")

    # Step 8: Analyze dishes
    print("[*] Analyzing dishes table...")
    cur.execute("ANALYZE dishes;")

    # Step 9: Verify final counts
    print("[*] Verifying final database state...")
    cur.execute("SELECT COUNT(*) FROM dishes WHERE is_quarantined = TRUE;")
    final_quarantined = cur.fetchone()[0]
    cur.execute("SELECT COUNT(*) FROM dishes WHERE is_quarantined = FALSE;")
    final_active = cur.fetchone()[0]
    cur.execute("SELECT COUNT(*) FROM dishes WHERE name IS NULL;")
    final_null_names = cur.fetchone()[0]

    cur.close()
    conn.close()

    elapsed = time.time() - overall_start
    print(f"\n[✓] Database bulk update completed successfully in {elapsed:.2f}s!")
    print(f"Total rows updated: {nullified_count + valid_count}")
    print(f"Active valid dishes: {final_active}")
    print(f"Quarantined rows: {final_quarantined}")
    print(f"Rows with null names (invalid noise): {final_null_names}")

if __name__ == "__main__":
    run_bulk_update()
