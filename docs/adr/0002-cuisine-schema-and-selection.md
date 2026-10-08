# 2. Database Schema Extension: Cuisine Reference & Geolocation

Date: 2026-10-07

## Status
Accepted

## Context
SpinBite needs to categorize restaurants and dishes by cuisine (e.g., Vietnamese, Mexican, Italian, Japanese). Google Maps provides primary and secondary cuisine categories for dining venues. The `restaurants` table in `crawl-menu` currently lacks an explicit cuisine column or join table.

Furthermore, candidate slices for the Spinning Wheel must be selected efficiently by geographical radius and rating.

## Decision
1. **Schema Extension**:
   - Add a `cuisine` column (`VARCHAR(100)`) or join table `restaurant_cuisines (restaurant_id, cuisine)` to the PostgreSQL database.
   - User will update/backfill cuisine values from Google Maps metadata.
   - In the Go backend, queries will filter restaurants via `WHERE cuisine = :cuisine` or join on `restaurant_cuisines`.

2. **Dish Filtering**:
   - Keep dish queries clean and direct without artificial client-side keyword blacklists or forced price constraints; reflect genuine menu snapshot extractions directly.

3. **Geographic Filtering**:
   - Hybrid geolocation in Flutter: Request user GPS coordinates (`lat`, `lng`). If denied or unavailable, smoothly fallback to the primary crawled metro coordinates (e.g. Dallas-Fort Worth metro: 32.7767, -96.7970).
   - Go backend uses PostGIS `ST_DWithin(r.location, ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography, :radius_meters)` for fast spatial bounding.

4. **Candidate Slice Selection**:
   - The Spinning Wheel will display 8 to 10 slices at a time.
   - The Go backend will query the top-rated candidate items within the radius and randomly sample 8–10 of them to populate the wheel.

## Consequences
- Clean, fast SQL queries without heuristic text parsing for cuisines.
- Graceful zero-friction experience for users regardless of location permissions.
- High-quality, appetizing options on every spin.
