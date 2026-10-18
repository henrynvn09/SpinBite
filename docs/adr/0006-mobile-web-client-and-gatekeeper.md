# 6. Mobile Web Client and Gatekeeper Authentication

Date: 2026-10-18

## Status
Accepted

## Context
A private mobile web experience is required under a dedicated `henry` subdomain (`https://henry.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org`) without exposing sensitive administrative operations or forcing users on mobile devices to re-authenticate on every visit. The mobile Flutter APK continues to consume `/api/v1/*` read endpoints on the apex domain.

## Decision
Build a dedicated lightweight single-page mobile web client hosted directly by the Go backend under the `henry` subdomain. Route this subdomain through the existing Cloudflare Tunnel and embed all static web assets in the Go binary using `embed.FS`.

Protect this host with a 256-character Access Passphrase loaded via `HENRY_ACCESS_PASSPHRASE`. Hash this secret at boot to a 32-byte SHA-256 digest, and verify unlock attempts using constant-time comparison against this digest.

When the user enters or pastes the passphrase on the unlock screen, the frontend client automatically saves it in browser `localStorage`. On page load, the frontend checks `localStorage` and automatically submits the passphrase to `POST /auth` if no valid session cookie exists.

Upon successful verification at `POST /auth`, issue a stateless HMAC-SHA256 signed Client Session cookie (`spinbite_henry_session`) with `HttpOnly`, `SameSite=Strict`, and a 1-year lifetime (`Max-Age=31536000`).

Support initial onboarding links via `/?key=<passphrase>` with log scrubbing middleware in Go to prevent secret exposure in access logs, immediately redirecting to clean `/`.

Protect the passphrase endpoint with an Auth Rate Limiter that enforces a maximum of 5 failed attempts per minute per IP. Trigger a 15-minute temporary lockout with HTTP 429 and `Retry-After: 900` when this threshold is exceeded.

Render an interactive HTML5 Canvas roulette wheel on the mobile web client with mode selection (Cuisine, Restaurant, Dish), dietary filter pills, and winner dialogs linking to Google Maps.

## Consequences
- The web client loads in under 100 KB on mobile cellular networks.
- No Node.js build tools or extra deployment containers are required.
- The passphrase is remembered across browser restarts via local storage and auto-authenticates against the backend.
- The existing Flutter mobile APK continues to function without configuration changes.
- Unauthenticated requests cannot read client assets or trigger protected actions.
- Brute-force attacks against the 256-character secret are neutralized by the 15-minute lockout.
