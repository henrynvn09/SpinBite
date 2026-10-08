# 4. Feature Flags and Cuisine Gating Architecture

Date: 2026-10-07

## Status
Accepted

## Context
During rollout, testing, and database backfilling, individual capabilities should be easily controlled without risking broken flows. Specifically, cuisine data is being backfilled progressively on the PostgreSQL side, and other capabilities (Veto, List view, Dietary filters, History) need to be testable or disablable in isolation.

## Decision
1. **Hardcoded Feature Toggles**:
   - Introduce a central, compile-time/hardcoded feature flags configuration in both the Flutter app (e.g. `FeatureFlags`) and Go backend (e.g. `config.FeatureFlags`).
   - Every major user-facing capability must be gated behind a boolean flag:
     - `enableRankedListView`: toggle for the Wheel vs. List switcher.
     - `enableVetoAction`: toggle for slice vetoing.
     - `enableDietarySettings`: toggle for Halal/Vegan/Vegetarian filtering.
     - `enableLocalHistory`: toggle for History & Bookmarks screens.

2. **Three-State Cuisine Feature Gating**:
   - The cuisine capability is controlled by a dedicated 3-state enum/flag:
     - `CuisineModeHardcoded`: Always use the hardcoded/preset top-10 cuisines.
     - `CuisineModeDatabase`: Fetch distinct cuisines from the live `restaurants` table.
     - `CuisineModeDisabled`: Completely hide the Cuisine spin mode and cuisine-related filters from the UI (focusing purely on Dish & Restaurant).

## Consequences
- Zero risk when deploying early: If the database `cuisine` column is still empty, the app runs either in `CuisineModeHardcoded` or `CuisineModeDisabled`.
- Clean incremental development and testing of every slice behind its respective flag.
