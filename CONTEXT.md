# SpinBite

A mobile decision-making app that helps diners overcome decision fatigue by filtering dishes, cuisines, and restaurants, offering a customizable spinning wheel across data ingested by the `crawl-menu` pipeline.

## Language

**Cuisine**:
A culinary classification (e.g., Vietnamese, Mexican, Italian) used as a decision facet.
_Avoid_: Food type, category, tag

**Dish**:
A specific culinary offering extracted from a restaurant's menu snapshot (e.g., Phở Bò, Birria Tacos).
_Avoid_: Item, plate, meal

**Restaurant**:
A physical dining establishment identified by name, location, rating, and menu snapshot from `crawl-menu`.
_Avoid_: Venue, place, store

**Spin Mode**:
The entity type targeted for a wheel spin (`Cuisine`, `Dish`, or `Restaurant`).
_Avoid_: Spin type, game mode

**Spin Order**:
The user-chosen sequence of narrowing choices (e.g., Cuisine → Dish → Restaurant, or Direct Restaurant Spin, or Dish → Restaurant).
_Avoid_: Workflow, wizard path

**Spinning Wheel**:
An interactive visual roulette component that randomly picks an item among active candidates.
_Avoid_: Randomizer, slot machine

**Slice**:
A single selectable wedge on the Spinning Wheel representing a candidate entity.
_Avoid_: Segment, piece, option

**Veto**:
Temporarily eliminating a slice from the wheel to trigger a re-spin without resetting the session.
_Avoid_: Blacklist, ban, delete

**History**:
A locally stored log of past spins and selected spots stored on device without requiring authentication.
_Avoid_: Log, audit trail, saved spins

**Bookmark**:
A user-saved restaurant or dish stored in local device storage.
_Avoid_: Favorite, starred

**Dietary Preference**:
User-level global settings (e.g., Halal, Vegan, Vegetarian) that automatically filter out non-qualifying dishes or restaurants.
_Avoid_: Filter tag, allergy

**Mobile Web Client**:
A Flutter Web build hosted under the `henry` subdomain for mobile browsers.
_Avoid_: Website, web page, portal

**Access Passphrase**:
A 256-character pre-shared secret string required to establish an authenticated session.
_Avoid_: Password, pin, credentials

**Client Session**:
A persistent authenticated state where the Access Passphrase is auto-remembered in browser local storage and validated via an HTTP session cookie on the server.
_Avoid_: Browser login, user account

**Auth Rate Limiter**:
A strict rate limiter that limits failed passphrase verification attempts per client IP.
_Avoid_: Firewall, IP blocker, traffic limiter

**Location Gate**:
A mandatory blocking full-screen overlay that halts application initialization and candidate queries until true device GPS coordinates are resolved, strictly forbidding any geographic fallbacks.
_Avoid_: Location prompt, GPS permission modal, fallback location

**Backend Error Alert**:
A blocking modal alert dialog that informs the user of API or network failures with an actionable retry button, preventing silent degradation.
_Avoid_: Toast, snackbar, error banner


