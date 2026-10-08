# Data Ingestion & Integration: `crawl-menu`

SpinBite directly queries the live PostgreSQL database populated by the companion project `crawl-menu`.

Reference: `/Users/henry/crawl-menu/DATA_HANDOFF.md`

---

## 1. Live Database Connection (Primary Contract)
- **Container**: `crawl_menu_db` (Docker on host machine)
- **Host / Port**: `localhost:5433` (Docker forwards host `5433` → container `5432`)
- **Database**: `crawl_menu`
- **User / Password**: `crawl` / `crawl_password`
- **Connection URI**:
  ```env
  DATABASE_URL=postgresql://crawl:crawl_password@localhost:5433/crawl_menu
  ```

---

## 2. Active Dataset Snapshot (Live Verified)
- **Indexed Restaurants**: 6,401 verified establishments (`WHERE processing_state = 'INDEXED'`)
- **Total Menu Dishes**: 302,621 individual dish records
- **Dietary Flags**: `SPICY` (5,605), `VEGETARIAN` (1,858), `VEGAN` (1,470), `GLUTEN_FREE` (36), `HALAL` (32)
- **Geographic Indexing**: PostGIS WGS84 `GEOGRAPHY(Point, 4326)` with spatial GiST indexing (`location` column)
- **Search Capabilities**:
  - Sub-3ms spatial radius lookups via `ST_DWithin`
  - pgvector 768-dim semantic search via HNSW indexes (`embedding <=> query_vector`)

---

## 3. Key Table Schemas for the Go Backend

### `restaurants`
- `id` (UUID, PK)
- `name` (VARCHAR)
- `address` (TEXT)
- `location` (GEOGRAPHY(Point, 4326)) — Extract with `ST_Y(location::geometry) as lat, ST_X(location::geometry) as lng`
- `google_place_id` (VARCHAR) — Used for direct Google Maps links
- `processing_state` (`INDEXED`, `DISCOVERED`, etc.) — *Always filter on `processing_state = 'INDEXED'`*

### `menus`
- `id` (UUID, PK)
- `restaurant_id` (UUID, FK)
- `is_current` (BOOLEAN) — *Always filter on `is_current = true`*
- `confidence_score` (FLOAT)

### `menu_sections`
- `id` (UUID, PK)
- `menu_id` (UUID, FK)
- `name` (VARCHAR) — Section headings (e.g., Appetizers, Tacos, Noodles, Desserts)
- `display_order` (INTEGER)

### `dishes`
- `id` (UUID, PK)
- `menu_id` (UUID, FK)
- `section_id` (UUID, FK)
- `name` (VARCHAR) — Dish title as printed
- `canonical_dish` (VARCHAR) — Normalized title for grouping
- `description` (TEXT)
- `base_price` (FLOAT)
- `embedding` (VECTOR(768)) — Google `text-embedding-004`
- `bounding_box` (JSONB)

### `dietary_flags`
- `dish_id` (UUID, FK)
- `flag_type` (`VEGAN`, `VEGETARIAN`, `GLUTEN_FREE`, `HALAL`, `SPICY`)

---

## 4. Google Maps Deep Link Generation
When a restaurant is chosen, construct the direct navigation URL using `google_place_id` or query coordinates:
- Via Place ID: `https://www.google.com/maps/search/?api=1&query={url_encoded_name}&query_place_id={google_place_id}`
- Fallback via Lat/Lng: `https://www.google.com/maps/search/?api=1&query={lat},{lng}`
