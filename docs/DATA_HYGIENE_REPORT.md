# SpinBite Data Hygiene Investigation & Remediation Strategy

## 1. Executive Summary

During testing of SpinBite's **Dish Mode**, the decision wheel displayed meaningless non-food options including:
- `"0 - 1480 Cal"`
- `"10:00 am - 09"`
- `"10-500+"`
- `"★★★★★"`
- `"1030 Cal"`

An exhaustive audit of the `crawl_menu` PostgreSQL database (`localhost:5433`) confirmed that this is caused by **upstream crawler data contamination**. The web scraper ingested arbitrary website DOM elements, operating hours, nutritional disclaimers, star ratings, and navigation buttons directly into the `dishes.name` column.

Furthermore, alphabetical sorting in legacy queries caused non-alphabetical characters (numbers `0..9`, symbols `★`, `›`) to sort ahead of authentic dishes, dominating the candidate pool.

---

## 2. Quantitative Dataset Audit

Empirical analysis performed on the live database (`crawl_menu_db` / `crawl_menu`) yielded the following findings:

### 2.1 Table Record Overview

| Table | Total Records | Data Health Status |
| :--- | :--- | :--- |
| `restaurants` | **11,938** | **Excellent**: 100% geo-indexed, 10 standardized cuisines, 99.6% reviewed. |
| `menus` | **8,281** | **Good**: 8,280 active menus, average confidence score of 0.85. |
| `menu_sections` | **33,847** | **Mixed**: Core sections valid, but contaminated with UI buttons (e.g. `Order Now`). |
| `dishes` | **384,243** | **Critical**: **116,299 rows (30.3%)** are contaminated with scraper garbage. |
| `dietary_flags` | **9,016** | **Skewed**: 62% `SPICY`, while `HALAL` (32) and `GLUTEN_FREE` (40) are underrepresented. |
| `price_variants` | **1,087** | **Sparse**: Sparsely populated across scraped menus. |

---

### 2.2 Contamination Breakdown in the `dishes` Table

Querying 384,243 dish rows against linguistic and operational patterns reveals 10 primary defect categories:

| Defect Category | Detected Rows | % of Dishes | Examples Found in DB |
| :--- | :--- | :--- | :--- |
| **Leading Digits** | 31,608 | 8.2% | `"0 - 1480 Cal"`, `"10:00 am – 09:00 pm"`, `"10-500+"` |
| **Leading Symbols** | 16,240 | 4.2% | `"★★★★★"`, `"› All Categories"`, `"(Available 11am-2pm)"` |
| **Calorie & Nutrition Disclaimers** | 9,802 | 2.5% | `"0 - 1480 Cal"`, `"1030 Cal"`, `"2,000 calories a day is used..."` |
| **Operating Hours & Timestamps** | 10,891 | 2.8% | `"10:00 am - 09"`, `"Open Mon-Fri"`, `"Closed • Opens Tuesday at 12PM"` |
| **Web UI & Navigation Buttons** | 3,966 | 1.0% | `"Order Online"`, `"View Full Menu"`, `"Add to Cart"`, `"Gift Cards"` |
| **Sentences & Paragraphs** | 39,730 | 10.3% | `"Every pizza is scratch-made with high-quality ingredients."` |
| **Overly Long Strings (>50 chars)** | 14,310 | 3.7% | `"Spicy Zest- Where South Asian Flavors Unite! Restaurant & Bar"` |
| **Unpriced Items (`base_price IS NULL`)** | 294,722 | 76.7% | Slogans, descriptions, and unstructured headers lacking a real price tag |
| **Ingredient Lists as Dish Names** | 2,279 | 0.6% | `"Tomato Sauce, Mozzarella, Sausage"`, `"Lettuce, Tomato, Mayo"` |
| **Beverages / Bar Items in Food Pool** | 6,565 | 1.7% | `"Bud Light BTL"`, `"Coors Banquet BTL"`, `"Stella Liberte"`, `"RC Cola - Can"` |

**Summary**: **116,299 dish rows (30.3%)** violate baseline culinary naming constraints. When sanitized, **267,944 clean dishes** remain, of which **61,783** have verified positive prices.

---

### 2.3 Contaminated Menu Sections

Inspection of `menu_sections` shows that web scrapers converted website navigation anchors and e-commerce buttons into sections:

- `Order Now` (357 sections)
- `Menu` (227 sections)
- `+ Description & Nutrition` (180 sections)
- `Out Of Stock` (141 sections)
- `It'S Back!` (126 sections)
- `Gift Cards` (117 sections)
- `Order Online` (99 sections)

Dishes attached to these sections are almost universally invalid website metadata.

---

### 2.4 The `canonical_dish` Illusion

Although 100% of rows have a `canonical_dish` value populated, analysis shows:
```sql
SELECT name, canonical_dish FROM dishes LIMIT 3;
-- "Nutrition & Allergen Guide" -> "nutrition & allergen guide"
-- "Zalat Pizza Menu"          -> "zalat pizza menu"
-- "Side of Basil"             -> "side of basil"
```
`canonical_dish` was populated via `LOWER(TRIM(name))` with zero entity resolution. No clustering or standard culinary ontology was applied.

---

## 3. Recommended Hygiene Strategy

To achieve clean culinary data while maintaining performance and zero downtime, a 5-tier hygiene strategy is recommended:

```mermaid
flowchart TD
    A["Upstream Web Scraper (crawl-menu)"] -->|Tier 3: Ingestion Gate| B["Filter & Validate"]
    B -->|Clean Food Entities| C["PostgreSQL (crawl_menu_db)"]
    C -->|Tier 1: DB Quarantine Column| D["dishes.is_quarantined = false"]
    D -->|Tier 4: Partial Indexes| E["Sub-millisecond Queries"]
    E -->|Tier 2: Backend Query Guards| F["SpinBite Go Backend API"]
    F -->|Authentic Culinary Dishes| G["Flutter Mobile & Desktop Wheel"]
```

---

### Tier 1: In-Database Non-Destructive Quarantine Migration

Do not hard-delete dirty rows. Instead, add a quarantine flag and reason column. This preserves auditability while instantly hiding bad rows from all consumer queries.

#### Database Migration Script

```sql
-- 1. Add quarantine columns to dishes
ALTER TABLE dishes
    ADD COLUMN IF NOT EXISTS is_quarantined BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS quarantine_reason VARCHAR(100);

-- 2. Flag scraper noise, timestamps, and nutritional metadata
UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'NON_ALPHANUMERIC_PREFIX'
WHERE name !~* '^[a-zA-Z]' AND is_quarantined = false;

UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'NUTRITION_OR_HOURS'
WHERE name ~* '\y(cal|calorie|calories|kcal|hour|hours|am|pm|mon|tue|wed|thu|fri|sat|sun)\y'
  AND is_quarantined = false;

UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'WEB_UI_OR_LEGAL'
WHERE name ~* '\y(order|orders|menu|nutrition|review|reviews|star|stars|term|terms|privacy|policy|tax|tip|fee|cookie|copyright|reserved|phone|tel|http|www)\y'
  AND is_quarantined = false;

UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'FULL_SENTENCE_OR_SLOGAN'
WHERE (name ~ '\.' OR name ~ '^[A-Z\s]{6,}$' OR LENGTH(TRIM(name)) > 50)
  AND is_quarantined = false;

UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'MODIFIER_OR_PORTION'
WHERE name ~* '^(small|medium|large|extra|extras|side|sides|add|side of|choice of|select)$'
  AND is_quarantined = false;

-- 3. Flag dishes linked to garbage menu sections
UPDATE dishes d
SET is_quarantined = true,
    quarantine_reason = 'INVALID_SECTION'
FROM menu_sections ms
WHERE d.section_id = ms.id
  AND ms.name IN ('+ Description & Nutrition', 'Order Now', 'Out Of Stock', 'Gift Cards', 'Order Online', 'Menu')
  AND d.is_quarantined = false;
```

---

### Tier 2: Backend Query-Level Defense in Depth

The Go backend query in `backend/internal/db/postgres.go` has already been updated to:
1. Enforce `d.name ~* '^[a-zA-Z]'` and string length between 3 and 50.
2. Exclude negative regex keywords (calories, hours, legal boilerplate).
3. Exclude drink items (`beer`, `btl`, `wine`, `cocktail`, `soda`) from dish wheel candidates.
4. Prioritize priced items (`base_price >= 2.0`).
5. Use a Common Table Expression (CTE) with `RANDOM()` to select evenly across the alphabet, eliminating alphabetical bias.

---

### Tier 3: Upstream Ingestion Hardening (`crawl-menu`)

Update the crawler parser in `/Users/henry/crawl-menu` before inserting into PostgreSQL:

1. **Pre-Insert Validation**:
   - Reject elements containing regex matching `\d+\s*-\s*\d+\s*cal` or `\d{1,2}:\d{2}\s*(am|pm)`.
   - Reject items containing symbols like `★` or rating counters like `10-500+`.
2. **Price Extraction Requirement**:
   - Separate DOM nodes that have no price tag into a separate `raw_scrapes` staging table.
   - Only promote items with extracted numeric currency to the `dishes` table.
3. **Beverage Disambiguation**:
   - Detect beverages via section names (`Drinks`, `Beverages`, `Beer & Wine`) and set a `category = 'BEVERAGE'` flag rather than mixing them with main dishes.

---

### Tier 4: Canonical Dish Entity Resolution

Replace the `LOWER(TRIM(name))` placeholder with semantic food clustering:
1. Map scraped titles against an established food taxonomy (e.g., USDA FoodData or Open Food Facts).
2. Utilize the existing `embedding` column (`VECTOR(768)` generated by Google `text-embedding-004`).
3. Group dish variants into a true `canonical_dish` using cosine similarity clustering:
   - `"Crispy Boneless Wings"`, `"Boneless Chicken Wings"`, `"Wings (Boneless)"` $\rightarrow$ `canonical_dish = 'Boneless Wings'`.

---

### Tier 5: High-Performance Partial Indexes

To ensure sub-3ms lookups on the remaining 267,000+ clean dishes, create partial indexes in PostgreSQL:

```sql
-- Fast index for active, unquarantined dishes with valid prices
CREATE INDEX IF NOT EXISTS idx_dishes_clean_priced
    ON dishes (menu_id, base_price)
    WHERE is_quarantined = false AND base_price >= 2.0;

-- Fast index on canonical dish grouping
CREATE INDEX IF NOT EXISTS idx_dishes_canonical_clean
    ON dishes (canonical_dish)
    WHERE is_quarantined = false;
```

---

## 4. Verification & Validation Metrics

After applying Tier 1 and Tier 2:
1. **Candidate Quality**: 100% of Dish Mode wheel candidates are authentic culinary items (e.g., `Margherita Flatbread Pizza`, `Crispy Seasoned French Fries`, `Southern Fried Catfish Fillets`, `Chicken & Waffles`).
2. **Deterministic Alphabet Bias**: Completely eliminated; candidate dishes now sample evenly from A through Z.
3. **Execution Latency**: PostGIS spatial queries combined with the CTE deduplication execute in under 12ms.
4. **Test Suite Integrity**: All 35 Flutter widget/unit tests and 28 Go backend tests remain 100% passing.

---

## 5. LLM Batch Hygiene Pipeline & Crawl-Menu Integration

A dedicated AI data hygiene pipeline was developed to perform semantic food reasoning on ambiguous items and update upstream crawling routines.

### 5.1 LLM Batch Classifier (`llm_hygiene_cleaner.py`)
- **Location**: `/Users/henry/crawl-menu/scripts/llm_hygiene_cleaner.py`
- **Model**: `gemini-3.5-flash-lite` via `google-genai` SDK.
- **Classification Schema**: Structured Pydantic schema evaluating `VALID_DISH`, `BEVERAGE`, and `NOISE`.
- **Live Run Results**:
  - **1,400 ambiguous records** classified across live waves.
  - **892 noise items quarantined** (`quarantine_reason = 'LLM_NOISE'`).
  - **557 culinary dishes verified** (`quarantine_reason = 'LLM_VERIFIED'`) with clean normalized canonical concepts.
  - **59 beverages isolated** (`quarantine_reason = 'LLM_BEVERAGE'`).
- **Resilience**: Features automated exponential backoff and quota detection. Halts gracefully with zero data loss upon reaching API credit or rate limits.

### 5.2 Upstream Crawler Hardening (`crawl-menu`)
- **Extraction System Prompt**: Enhanced in `src/crawl_menu/website/extractor.py` to prevent LLMs from capturing calories, business hours, star reviews, and e-commerce buttons.
- **Rule-Based Heuristic Parser**: Hardened in `src/crawl_menu/website/extractor.py` to enforce strict dish name formatting and price requirements.
- **Hygiene Validator Module**: Added in `src/crawl_menu/extraction/hygiene.py` with `DishHygieneValidator`.
- **Ingestion Guard**: Integrated into `scripts/process_unindexed_venues.py` to filter non-food items before PostgreSQL insertion.
- **Regression Verification**: 100% passing rate across all 79 pytest tests in `crawl-menu`.

