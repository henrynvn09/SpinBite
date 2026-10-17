# SpinBite Invalid Rows Audit & Re-Crawl Specification

## 1. Executive Summary

Empirical data hygiene processing across the PostgreSQL database (`crawl_menu_db` on `localhost:5433`, table `public.dishes`) identified and neutralized crawler noise.
All invalid rows were sanitized by setting non-food fields to `NULL` (`name = NULL`, `canonical_dish = NULL`, `description = NULL`, `base_price = NULL`) and flagging `is_quarantined = TRUE` with `quarantine_reason = 'LLM_NOISE'`.

---

## 2. Invalid Rows Quantitative Count

| Metric | Count | Percentage |
| :--- | :--- | :--- |
| **Total Catalog Dishes in Database** | **384,243** | 100.00% |
| **Active Authentic Culinary Dishes** | **327,690** | 85.28% |
| **Quarantined Invalid Noise Rows** | **56,553** | 14.72% |
| **Rows with Dish Name Set to NULL** | **56,553** | 14.72% |
| **Total Restaurants Evaluated** | **8,281** | 100.00% |
| **Restaurants with 100% Clean Menus** | **2,633** | 31.80% |
| **Restaurants with Partial Noise Quarantined** | **5,641** | 68.12% |
| **Restaurants with 0 Valid Dishes Remaining (Empty Menus)** | **7** | 0.08% |

---

## 3. High-Priority Venues: Zero Valid Dishes Remaining

These seven restaurants had 100% of their scraped dishes flagged as website boilerplate, operating hours, or tracking strings.
They currently have zero active dishes in SpinBite and require immediate re-crawling:

| Restaurant Name | Address | Google Place ID | Quarantined Noise Rows | Active Valid Dishes |
| :--- | :--- | :--- | :--- | :--- |
| **Taste of Asia** | 130 NW John Jones Dr #206, Burleson, TX 76028 | `0x864e69f5b4e07c31:0x2c675714b09b649f` | 202 | 0 |
| **04 La DUNI Baking & Coffee Studio** | 2612 Irving Blvd, Dallas, TX 75207 | `0x864e9f215dcaf3d3:0x7e96762ced988e05` | 40 | 0 |
| **BURRO-ITOS** | 100 McKinney St, Farmersville, TX 75442 | `0x864bf7322eb42711:0x60038188389acbc4` | 22 | 0 |
| **Memphis** | 5000 Belt Line Rd Ste 500, Dallas, TX 75254 | `0x864c213a0bb62b89:0xaa00120d6c8c1025` | 13 | 0 |
| **171 Food Row** | 209 State Hwy 171, Godley, TX 76044 | `0x864e3de11ddfff85:0x8beedaec3cc1f601` | 9 | 0 |
| **DELI NEWS FRISCO** | 3685 Preston Rd #185, Frisco, TX 75034 | `0x864c3df109a2f48d:0xbef47f0a5eb99d03` | 5 | 0 |
| **Deli News Dallas** | 17062 Preston Rd Ste 100, Dallas, TX 75248 | `0x864c23d87537b391:0xec044699d64020a7` | 5 | 0 |

---

## 4. Top Venues with Heavy Scraper Noise

The following venues had over 100 invalid noise entries quarantined while retaining valid food options.
Re-crawling these venues will restore missing menu sections (e.g. appetizers, desserts, and entrees that were improperly extracted):

| Restaurant Name | Google Place ID | Active Dishes | Quarantined Noise Rows | Primary Ingested Noise Types |
| :--- | :--- | :--- | :--- | :--- |
| **HaiDiLao Hot Pot Frisco** | `0x864c3de34ecd9c6b:0xa8f393e2f7eaa1ef` | 96 | 249 | Broth options, ingredient checklists, condiment stations |
| **The Port of Peri Peri** | `0x864c1909d1bbe0f9:0x9ae940e11d935898` | 56 | 136 | Spice selection headers, side choices, wing quantities |
| **Genroku Grill** | `0x864c1f72aa819bdb:0x1fddf41f2b9cecef` | 109 | 125 | Calorie annotations, sushi combos, combo headers |
| **Mitsuwa Japanese Food Hall** | `0x864c19c4d87ec415:0xa771f39c29b97845` | 121 | 122 | Grocery barcodes, kiosk instructions, stall numbers |
| **Mitsuwa Marketplace** | `0x864c19c494599741:0x979b6269030c5543` | 121 | 122 | Supermarket aisles, food court vendors |
| **Mama's Daughters' Diner** | `0x864c278f354fdbad:0xa2a9e1a763c8bb8b` | 239 | 120 | Daily blue plate special dates, pie slice counters |
| **Taqueria** | `0x864ea5b7f62528fd:0x94ef61e054d028e3` | 48 | 118 | Salsa choices, taco count options, combo side notes |
| **MoMo's Pasta** | `0x864e9f20f31a6a67:0x30113c1196823fe4` | 23 | 118 | Wine pairings, pasta size options, allergy disclaimers |
| **apizza** | `0x864c23491aa5a3a5:0xbf2f4404ea890c43` | 212 | 105 | Topping additions, crust choices, slice sizing |
| **IHOP** | `0x864e872e73e06109:0xb3c8e8c630b08e17` | 173 | 99 | Calorie ranges (`0 - 1480 Cal`), syrup types |

---

## 5. Machine-Readable Manifest

The target manifest of all 5,648 affected venues is exported at:
[data/affected_venues_for_recrawl.json](file:///Users/henry/Downloads/SpinBite/data/affected_venues_for_recrawl.json)
