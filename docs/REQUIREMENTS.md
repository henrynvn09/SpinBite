# SpinBite Product Requirements Document (PRD)

## 1. Executive Summary & Goals
**SpinBite** is a friction-free mobile application (built with **Flutter** and backed by a **Go API**) designed to eliminate dining decision fatigue. It taps into the rich restaurant and menu database ingested by `crawl-menu`.

Users can spin an interactive wheel or view ranked lists across **Cuisines**, **Dishes**, or **Restaurants** in **any order they choose**.

---

## 2. Core Constraints & Tenets
1. **Zero Barrier (No Login / Single-Use)**: Open the app and start deciding immediately. No signup, no password, no onboarding walls.
2. **Flexible Decision Flow**: The user is never forced into a rigid sequence. They can decide by cuisine, jump straight to dishes, or pick a restaurant immediately.
3. **Local-First State**: User history, bookmarks, and dietary preferences persist on the device (`shared_preferences` / local storage).
4. **Action-Oriented Outcome**: Ending a decision always leads directly to a real destination (Google Maps deep link with address and ratings).

---

## 3. Feature Breakdown

### Feature 1: The Multi-Mode Spinning Wheel
*An interactive roulette component that displays candidate slices and rotates with realistic deceleration.*

* **Mode Selector**: Top toggle allows instant switching between:
  1. `🍜 Cuisine` (e.g., Vietnamese, Mexican, Italian, Thai, American)
  2. `🍲 Dish` (e.g., Phở Bò, Birria Tacos, Margherita Pizza, Pad Thai)
  3. `🏪 Restaurant` (e.g., Pho Saigon, Taqueria Los Gallos, Trattoria Lucca)
* **Wheel Slice Capacity**: Dynamically loads 8 to 10 candidates per spin.
* **Candidate Sampling Strategy**: The backend selects candidates from the highest-rated qualifying items within the geographic radius and randomly samples 8–10 of them.
* **Spin Action**: Triggered via center button or tap-to-spin.
* **Slice Management (Candidate Sheet)**:
  - Slide-up bottom sheet showing the active items on the wheel.
  - Ability to tap a checkbox to include/exclude specific items before spinning.

---

### Feature 2: Flexible Flow & Transition Bridges
*Allows the user to customize their decision path in any order.*

* **Cuisine Identification**: Relies on a direct `cuisine` attribute on restaurants (sourced from Google Maps categories).
* **Location Handling**: Hybrid GPS — queries using device coordinates if granted, with automatic zero-error fallback to the default crawled metro area (DFW).
* **Path A: Cuisine First**
  - Wheel spins and lands on: `Vietnamese`
  - Result card offers:
    - ➡️ **"Spin Vietnamese Dishes"** (Wheel switches to dishes filtered by Vietnamese).
    - 📋 **"Show Top Vietnamese Restaurants"** (Opens list of restaurants).
    - 🔄 **"Re-spin / Veto"**
* **Path B: Dish First**
  - Wheel spins and lands on: `Phở Bò`
  - Result card offers:
    - 🏪 **"Spin Restaurants Serving Phở Bò"** (Wheel switches to candidate restaurants).
    - 📋 **"View Ranked Restaurants"** (List sorted by rating).
    - 🔄 **"Re-spin / Veto"**
* **Path C: Direct Restaurant**
  - User just wants a place to eat now. Wheel spins across all qualified local restaurants.
  - Result card offers:
    - 🗺️ **"Open in Google Maps"**
    - 🔄 **"Re-spin / Veto"**


---

### Feature 3: Re-Spin & Veto Mechanics
*Eliminates friction when a user or group dislikes an outcome.*

* **Quick Re-spin (🔄)**: Spins the exact same wheel again.
* **Veto Slice (🚫)**: Removes the winning slice from the current wheel and re-spins among the remaining candidates without restarting the session.

---

### Feature 4: Ranked List View ("Don't Feel Like Spinning?")
*Alternative viewing mode for users who prefer scanning.*

* **Floating Toggle**: Easily switch between `🎡 Wheel View` and `📋 List View`.
* **List Sorting**:
  - Automatically sorts restaurants by **Rating (highest first)** and review count.
  - Dishes listed with their extracted prices and restaurant counts.
* **Quick Map Link**: Every restaurant card has an external link icon to Google Maps.

---

### Feature 5: Settings & Dietary Preferences (Global Filter)
*Clean, unobtrusive settings accessible via top corner (⚙️).*

* **Dietary Flags** (integrated from `crawl-menu` metadata):
  - `[ ] Halal`
  - `[ ] Vegetarian`
  - `[ ] Vegan`
* **Behavior**: When enabled, the Go backend automatically excludes non-qualifying dishes and restaurants from all wheel slices and lists.
* **Radius / Location**: Defaults to active crawled area with option to adjust distance.

---

### Feature 6: Local History & Bookmarks
*Stored on-device without needing user accounts.*

* **Recent Spins**: A chronological timeline of past winning results (e.g., *"Yesterday: Phở Bò at Pho Saigon"*).
* **Bookmarks**: One-tap bookmark (⭐️) on any restaurant or dish to save for future reference.

---

### Feature 7: Direct Google Maps Navigation
*No internal complex map rendering needed for MVP.*

* Tapping **"Open in Google Maps"** opens the native Google Maps app (or browser fallback) directly to the restaurant's Place ID / location coordinates for instant directions.

---

## 4. UI / UX Screen Inventory (For Your Planning & Design)

| Screen | Key Elements / Widgets |
| :--- | :--- |
| **1. The Spin Arena (Home)** | • Top bar: Logo, Filter chip indicator, History button, Settings button<br>• Segmented Mode Tab: `[ Cuisine \| Dish \| Restaurant ]`<br>• Interactive Wheel Widget with Center Spin button<br>• View Mode Toggle: `[ 🎡 Wheel \| 📋 List ]`<br>• "Edit Slices" bottom drawer trigger |
| **2. Ranked List View** | • Search / quick filter bar<br>• Card list: Name, Rating (★ 4.8), Cuisines, Address snippet<br>• Direct `Open Maps` button on each card |
| **3. Winner Dialog / Modal** | • Celebration animation / confetti<br>• Winner Name & Category / Rating<br>• Contextual Bridge buttons: (e.g. "Spin Dishes for this Cuisine", "View Places")<br>• Secondary buttons: "Re-spin", "Veto & Re-spin", "Google Maps" |
| **4. Settings Screen** | • Toggle switches: Halal, Vegetarian, Vegan<br>• Reset history button |
| **5. History & Bookmarks Screen**| • Segmented tabs: `[ History \| Saved Places ]`<br>• Tap item to re-spin or view on Google Maps |


---

## 5. Technical Architecture Summary

```
   ┌─────────────────────────────────────────────────────────┐
   │                    FLUTTER CLIENT                       │
   │  • Wheel Painter & Physics Animation                    │
   │  • State Management (Riverpod / Provider / Bloc)        │
   │  • Local Storage (shared_preferences / Hive)            │
   └───────────────────────────┬─────────────────────────────┘
                               │ REST / JSON (HTTP)
                               ▼
   ┌─────────────────────────────────────────────────────────┐
   │                     GO BACKEND                          │
   │  • Fast router (Chi / Gin)                              │
   │  • Query Builder with dietary & cuisine filters         │
   └───────────────────────────┬─────────────────────────────┘
                               │ SQL
                               ▼
   ┌─────────────────────────────────────────────────────────┐
   │               crawl_menu POSTGRESQL DB                  │
   │  • restaurants, menus, menu_snapshots, dishes           │
   │  • ratings, place_ids, dietary_flags                    │
   └─────────────────────────────────────────────────────────┘
```

---

## 6. UI / UX Design System & Skill Integration
All Flutter UI implementation, screens, widgets, color palettes, and motion must adhere to the design system established via the **`ui-ux-pro-max`** skill:
- **Design System Document**: [docs/DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md)
- **Palette**: Vibrant & Block-Based (Flame Red `#DC2626`, Warm Coral `#F87171`, Warm Gold `#A16207`, Deep Bordeaux `#450A0A`, Cream Background `#FEF2F2`).
- **Typography**: `Playfair Display SC` (headings/accents) + `Karla` (body/chips).
- **Performance Rules**:
  - `RepaintBoundary` must wrap rotating wheel painters to prevent full-screen re-renders.
  - Haptic feedback integration (`selectionClick` for ticks, `mediumImpact` on stop).
  - Minimum touch targets of 48×48dp across all interactive elements.
- **Skill Reference**: When implementing or reviewing UI code, agents must invoke `ui-ux-pro-max` for verification and component-level best practices.


