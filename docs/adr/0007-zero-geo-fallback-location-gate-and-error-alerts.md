# 7. Zero Geographic Fallback, Universal Location Gate, and Backend Error Alerts

Date: 2026-10-18

## Status
Accepted

## Context
When location services or permissions were unavailable, the application previously fell back to default Downtown Dallas coordinates (32.7767, -96.7970). This caused diners in other cities (such as Garland) with a 4-mile radius filter to receive restaurant recommendations located in East Dallas (e.g., El Palenque at 5431 E Grand Ave). Furthermore, backend request errors were only visible when the candidate list was empty, leaving users uninformed when network or server failures occurred while stale candidates existed.

## Decision
1. Eliminate all geographic fallback coordinates across the client application.
2. Make `latitude` and `longitude` in `WheelState` nullable `double?`, initialized to `null`.
3. Guard all candidate fetch operations so no API requests execute while coordinates are null.
4. Render a universal full-screen `LocationGate` overlay on application launch that blocks wheel interaction across all spin modes until real device GPS coordinates resolve.
5. Handle permanent permission denials (`deniedForever`) with platform-specific instructions. On Web, display an illustrated guide showing how to allow location via the browser address bar site settings, paired with a Check Again button. On Mobile, provide an Open App Settings button linking to OS application permissions.
6. Present a modal `BackendErrorAlert` dialog displaying the error message and an actionable Retry button whenever an API request fails (network outage, HTTP 5xx, timeout, or rate limit).
7. Guard the error alert with a single-active dialog flag to prevent popup stacking during concurrent background failures.
8. Retain existing wheel candidates on error to prevent visual UI collapse while prompting the user to retry.

## Consequences
- Diners will never receive recommendations from an arbitrary default city.
- The client application enforces true device location before executing candidate queries.
- Web and mobile users have an explicit, guided path to recover from blocked browser or OS permissions.
- API and network errors are surfaced immediately with transparent feedback and retry controls.
