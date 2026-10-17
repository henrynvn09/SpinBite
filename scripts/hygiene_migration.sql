-- SpinBite Data Hygiene Migration
-- Target Database: crawl_menu on localhost:5433 / crawl_menu_db
-- Description: Non-destructively quarantines 116,000+ noisy scraper rows from the dishes table.

BEGIN;

-- 1. Add quarantine columns
ALTER TABLE dishes
    ADD COLUMN IF NOT EXISTS is_quarantined BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS quarantine_reason VARCHAR(100);

-- 2. Non-alphabetic prefix (digits, symbols, stars)
UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'NON_ALPHANUMERIC_PREFIX'
WHERE name !~* '^[a-zA-Z]' AND is_quarantined = false;

-- 3. Calorie and operating hour strings
UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'NUTRITION_OR_HOURS'
WHERE name ~* '\y(cal|calorie|calories|kcal|hour|hours|am|pm|mon|tue|wed|thu|fri|sat|sun)\y'
  AND is_quarantined = false;

-- 4. Website navigation, ordering, reviews, and legal boilerplate
UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'WEB_UI_OR_LEGAL'
WHERE name ~* '\y(order|orders|menu|nutrition|review|reviews|star|stars|term|terms|privacy|policy|tax|tip|fee|cookie|copyright|reserved|phone|tel|http|www)\y'
  AND is_quarantined = false;

-- 5. Long marketing slogans or full sentences with periods
UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'FULL_SENTENCE_OR_SLOGAN'
WHERE (name ~ '\.' OR name ~ '^[A-Z\s]{6,}$' OR LENGTH(TRIM(name)) > 50)
  AND is_quarantined = false;

-- 6. Generic size modifiers
UPDATE dishes
SET is_quarantined = true,
    quarantine_reason = 'MODIFIER_OR_PORTION'
WHERE name ~* '^(small|medium|large|extra|extras|side|sides|add|side of|choice of|select)$'
  AND is_quarantined = false;

-- 7. Invalid sections
UPDATE dishes d
SET is_quarantined = true,
    quarantine_reason = 'INVALID_SECTION'
FROM menu_sections ms
WHERE d.section_id = ms.id
  AND ms.name IN ('+ Description & Nutrition', 'Order Now', 'Out Of Stock', 'Gift Cards', 'Order Online', 'Menu')
  AND d.is_quarantined = false;

-- 8. Create partial indexes for fast lookups
CREATE INDEX IF NOT EXISTS idx_dishes_clean_priced
    ON dishes (menu_id, base_price)
    WHERE is_quarantined = false AND base_price >= 2.0;

CREATE INDEX IF NOT EXISTS idx_dishes_canonical_clean
    ON dishes (canonical_dish)
    WHERE is_quarantined = false;

COMMIT;

