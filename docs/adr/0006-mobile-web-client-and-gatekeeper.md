# 6. Mobile Web Client and Gatekeeper Authentication

Date: 2026-10-18

## Status
Accepted

## Context
A private mobile web experience is required under a dedicated `henry` subdomain (`https://henry.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org`) without exposing sensitive administrative operations or forcing users on mobile devices to re-authenticate on every visit. The mobile Flutter APK continues to consume `/api/v1/*` read endpoints on the apex domain.

## Decision
Build and host the mobile web client using the existing Flutter codebase compiled for web (`flutter build web --release`). Serve the compiled Flutter Web assets from the Go backend on the `henry` subdomain (`https://henry.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org`).

Protect access to the Flutter Web application with a server-side gatekeeper. If a visitor arrives without a valid `spinbite_henry_session` cookie, the Go backend serves an instantaneous, lightweight HTML unlock screen instead of the Flutter bundle.

The unlock screen validates the 256-character Access Passphrase loaded via `HENRY_ACCESS_PASSPHRASE`. The backend compares the SHA-256 digest of incoming passphrases against the boot digest in constant time.

When the user enters the passphrase, the unlock page saves it to browser `localStorage` and submits `POST /auth`. Upon verification, the backend issues an `HttpOnly`, `SameSite=Strict`, 1-year HMAC session cookie. The page reloads and boots the full Flutter Web application.

Support onboarding links via `/?key=<passphrase>` with Go log scrubbing middleware that scrubs query secrets before writing to access logs, redirecting to clean `/`.

Protect `POST /auth` with an Auth Rate Limiter that allows a maximum of 5 failed attempts per minute per IP. Trigger a 15-minute temporary lockout returning HTTP 429 and `Retry-After: 900` when the threshold is exceeded.

## Consequences
- 100% visual and behavioral parity with the Android Flutter application, including wheel physics and animations.
- Zero code duplication between mobile and web clients.
- Unauthenticated visitors cannot download or inspect the compiled Flutter Web application bundle.
- The unlock screen loads instantly in under 50ms without waiting for Flutter engine initialization.
- The passphrase is automatically remembered in browser local storage for seamless background session restoration.
- The existing Android Flutter APK continues to function without modifications.
- Brute-force attacks against the 256-character passphrase are neutralized by the 15-minute lockout.
