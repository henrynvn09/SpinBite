# SpinBite Design System (UI/UX Pro Max)

Generated via `ui-ux-pro-max` intelligence for **SpinBite** mobile app (Flutter).

---

## 1. Visual Theme & Style
- **Archetype**: Vibrant & Block-Based (Warm, energetic, playful culinary palette).
- **Core Mood**: Appetizing, high-contrast, tactile, modern foodie aesthetic.
- **Tone**: Fun, zero-friction, decision-enabling.

---

## 2. Color Tokens (Flutter Material 3 ColorScheme)

| Token Name | Hex Code | Flutter Definition | Usage |
| :--- | :--- | :--- | :--- |
| **Primary (Flame Red)** | `#DC2626` | `Color(0xFFDC2626)` | Brand accents, main CTA ("SPIN!"), winner badges |
| **On Primary** | `#FFFFFF` | `Color(0xFFFFFFFF)` | Text/icons on primary buttons |
| **Secondary (Warm Coral)** | `#F87171` | `Color(0xFFF87171)` | Active mode pills, secondary buttons, wheel slice contrast |
| **Accent / Gold** | `#A16207` | `Color(0xFFA16207)` | Star ratings (★), celebratory confetti, highlight rings |
| **Background (Light)** | `#FEF2F2` | `Color(0xFFFEF2F2)` | App scaffold background |
| **Surface / Card** | `#FFFFFF` | `Color(0xFFFFFFFF)` | Bottom sheets, restaurant cards, wheel background |
| **Text Primary (Bordeaux Dark)** | `#450A0A` | `Color(0xFF450A0A)` | Headings, restaurant titles, high-contrast labels |
| **Text Secondary / Muted** | `#475569` | `Color(0xFF475569)` | Subtitles, review counts, addresses |
| **Border / Divider** | `#FECACA` | `Color(0xFFFECACA)` | Card outlines, tab borders, subtle dividers |

### Dark Mode Tokens (Auto-inverted)
- **Dark Background**: `#181111`
- **Dark Surface / Card**: `#261C1C`
- **Dark Text Primary**: `#FEE2E2`

---

## 3. Typography
- **Headings / Big Accents**: `Playfair Display SC` or bold rounded serif/sans for food personality.
- **Body & Labels**: `Karla` (Clean, legible, modern geometric sans-serif).
- **Minimum Body Size**: 14sp (body), 12sp (captions). Headings 24–32sp bold.

---

## 4. UI/UX Pro Max Rules Scoped to Flutter Mobile

### Touch Targets & Safe Areas (Critical)
- **Minimum Touch Target**: `48x48dp` for all buttons, veto icons, and mode chips.
- Always wrap main layouts in `SafeArea` to respect iOS notches and Android navigation bars.

### Animation Performance (Wheel & Transitions)
- **RepaintBoundary**: Wrap the rotating canvas/wheel inside a `RepaintBoundary` so spinning does NOT trigger full-screen repaints at 60/120fps.
- **Physics Curve**: Decelerate with a realistic cubic ease-out curve (`Curves.easeOutCubic` or `Curves.decelerate`) over 3.0 to 4.5 seconds.
- **Haptic Feedback**: Trigger subtle haptic clicks (`HapticFeedback.selectionClick()`) as each wheel peg passes the pointer, and heavy impact (`HapticFeedback.mediumImpact()`) on winner stop.

### Progressive Disclosure & Visual Hierarchy
- Keep the main screen clean: Show the **Mode Tabs**, **The Wheel**, and **The Spin Button**.
- Keep secondary configuration (Dietary toggles, Slice management) in lightweight modal bottom sheets (`showModalBottomSheet` with rounded top corners `BorderRadius.vertical(top: Radius.circular(24))`).
