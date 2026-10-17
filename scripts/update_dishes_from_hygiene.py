"""Apply LLM hygiene batch cleaning results to crawl_menu PostgreSQL database."""
import json
import os
import sys
import psycopg2

DB_URL = os.environ.get(
    "DATABASE_URL",
    "postgresql://crawl:crawl_password@localhost:5433/crawl_menu"
)

def update_from_jsonl(file_path: str):
    if not os.path.exists(file_path):
        print(f"File not found: {file_path}")
        sys.exit(1)

    records = []
    with open(file_path, "r", encoding="utf-8") as f:
        for line in f:
            if line.strip():
                records.append(json.loads(line))

    print(f"Loaded {len(records)} hygiene records from {file_path}")

    conn = psycopg2.connect(DB_URL)
    cur = conn.cursor()

    nullified_count = 0
    updated_valid_count = 0

    for rec in records:
        dish_id = rec.get("dish_id")
        is_valid = rec.get("is_valid", False)

        if not is_valid:
            cur.execute("""
                UPDATE dishes
                SET name = NULL,
                    canonical_dish = NULL,
                    description = NULL,
                    is_quarantined = TRUE,
                    quarantine_reason = 'LLM_NOISE'
                WHERE id = %s
            """, (dish_id,))
            nullified_count += cur.rowcount
        else:
            cur.execute("""
                UPDATE dishes
                SET name = %s,
                    canonical_dish = %s,
                    description = %s,
                    is_quarantined = FALSE,
                    quarantine_reason = NULL
                WHERE id = %s
            """, (
                rec.get("dish_name"),
                rec.get("canonical_dish"),
                rec.get("description"),
                dish_id
            ))
            updated_valid_count += cur.rowcount

    conn.commit()
    conn.close()

    print(f"Successfully applied database updates.")
    print(f"Rows nullified and quarantined: {nullified_count}")
    print(f"Rows updated with cleaned food details: {updated_valid_count}")

if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else "data/cleaned_dishes.jsonl"
    update_from_jsonl(target)
