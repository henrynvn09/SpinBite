#!/usr/bin/env python3
"""Helper script to extract 50 dish rows from PostgreSQL that need LLM classification.
Excludes dish IDs already present in data/llm_hygiene_records.jsonl.
"""

import json
import os
import sys
from pathlib import Path
import psycopg
REPO_ROOT = Path(__file__).resolve().parents[1]
JSONL_PATH = REPO_ROOT / "data" / "llm_hygiene_records.jsonl"

def get_processed_ids() -> set:
    if not JSONL_PATH.exists():
        return set()
    processed = set()
    with open(JSONL_PATH, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                data = json.loads(line)
                if "id" in data:
                    processed.add(data["id"])
            except Exception:
                pass
    return processed

def main():
    limit = int(sys.argv[1]) if len(sys.argv) > 1 else 50
    processed_ids = get_processed_ids()
    
    conn = psycopg.connect("postgresql://crawl:crawl_password@localhost:5433/crawl_menu")
    with conn.cursor() as cur:
        # Fetch candidate dishes that have not been quarantined yet and have not been processed
        cur.execute("""
            SELECT d.id::text, d.name, COALESCE(d.description, ''), d.base_price, r.name, COALESCE(ms.name, '')
            FROM dishes d
            JOIN menus m ON d.menu_id = m.id
            JOIN restaurants r ON m.restaurant_id = r.id
            LEFT JOIN menu_sections ms ON d.section_id = ms.id
            WHERE d.is_quarantined = false 
              AND (d.quarantine_reason IS NULL OR d.quarantine_reason = '')
            ORDER BY (d.base_price IS NULL) DESC, d.id
            LIMIT 1500;
        """)
        rows = cur.fetchall()
    
    candidates = []
    for r in rows:
        dish_id = r[0]
        if dish_id in processed_ids:
            continue
        candidates.append({
            "id": dish_id,
            "name": r[1],
            "description": r[2],
            "base_price": r[3],
            "restaurant_name": r[4],
            "section_name": r[5]
        })
        if len(candidates) >= limit:
            break
            
    print(json.dumps(candidates, indent=2))

if __name__ == "__main__":
    main()
