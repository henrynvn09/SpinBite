# Database Migration Guide: Google Maps Metadata

Run this migration on the `crawl_menu` database (running on port `5433`) to support **Cuisine**, **Rating**, **Review Count**, and **Price Level** for SpinBite.

---

## 1. SQL Migration Script

You can run this via `psql` or any DB client connected to `postgresql://crawl:crawl_password@localhost:5433/crawl_menu`:

```sql
-- 1. Add cuisine, rating, review count, and price level columns to restaurants
ALTER TABLE restaurants
    ADD COLUMN IF NOT EXISTS cuisine VARCHAR(100),
    ADD COLUMN IF NOT EXISTS rating NUMERIC(3, 2) DEFAULT 4.5,
    ADD COLUMN IF NOT EXISTS review_count INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS price_level SMALLINT DEFAULT 2;

-- 2. Add an index on cuisine for fast filtering
CREATE INDEX IF NOT EXISTS idx_restaurants_cuisine 
    ON restaurants (cuisine) 
    WHERE processing_state = 'INDEXED';

-- 3. Add an index for rating queries within geography
CREATE INDEX IF NOT EXISTS idx_restaurants_rating 
    ON restaurants (rating DESC) 
    WHERE processing_state = 'INDEXED';
```

---

## 2. Google Maps API / Scraping Field Mapping

When you pull or backfill data from Google Places (Place Details or Places Search API), map the fields as follows:

| Database Column | Data Type | Google Maps / Places API Field | Example Value | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `cuisine` | `VARCHAR(100)` | `primary_type_display_name` or first category from `types` | `"Vietnamese"`, `"Mexican"`, `"Italian"`, `"Japanese"` | Title-cased culinary name |
| `rating` | `NUMERIC(3, 2)` | `rating` | `4.6` | Float between 1.0 and 5.0 |
| `review_count` | `INTEGER` | `user_ratings_total` | `542` | Total number of Google reviews |
| `price_level` | `SMALLINT` | `price_level` | `1`, `2`, `3`, `4` | Google price tier ($ to $$$$) |

---

## 3. How to Execute the Migration Now

### Option A: Via Docker `exec` Command
```bash
docker exec -i crawl_menu_db psql -U crawl -d crawl_menu << 'EOF'
ALTER TABLE restaurants
    ADD COLUMN IF NOT EXISTS cuisine VARCHAR(100),
    ADD COLUMN IF NOT EXISTS rating NUMERIC(3, 2) DEFAULT 4.5,
    ADD COLUMN IF NOT EXISTS review_count INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS price_level SMALLINT DEFAULT 2;

CREATE INDEX IF NOT EXISTS idx_restaurants_cuisine 
    ON restaurants (cuisine) 
    WHERE processing_state = 'INDEXED';

CREATE INDEX IF NOT EXISTS idx_restaurants_rating 
    ON restaurants (rating DESC) 
    WHERE processing_state = 'INDEXED';
EOF
```

### Option B: Via Python in `crawl-menu`
```python
import psycopg2

conn = psycopg2.connect("postgresql://crawl:crawl_password@localhost:5433/crawl_menu")
with conn.cursor() as cur:
    cur.execute("""
        ALTER TABLE restaurants
            ADD COLUMN IF NOT EXISTS cuisine VARCHAR(100),
            ADD COLUMN IF NOT EXISTS rating NUMERIC(3, 2) DEFAULT 4.5,
            ADD COLUMN IF NOT EXISTS review_count INTEGER DEFAULT 0,
            ADD COLUMN IF NOT EXISTS price_level SMALLINT DEFAULT 2;
        CREATE INDEX IF NOT EXISTS idx_restaurants_cuisine ON restaurants (cuisine) WHERE processing_state = 'INDEXED';
        CREATE INDEX IF NOT EXISTS idx_restaurants_rating ON restaurants (rating DESC) WHERE processing_state = 'INDEXED';
    """)
conn.commit()
print("Migration applied successfully!")
```

---

## 4. SpinBite Go Backend Contract
With these columns present:
- `GET /api/v1/cuisines`: Runs `SELECT DISTINCT cuisine FROM restaurants WHERE cuisine IS NOT NULL AND processing_state = 'INDEXED' ORDER BY cuisine`. If 0 rows are returned (before your backfill completes), it gracefully returns the curated top 10 fallback (`Vietnamese`, `Mexican`, `Italian`, `Japanese`, `Thai`, `American`, `BBQ`, `Indian`, `Korean`, `Mediterranean`).
- `GET /api/v1/restaurants`: Orders by `rating DESC, review_count DESC`.
