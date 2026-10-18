# 6. Mobile Web Client and Gatekeeper Authentication

Date: 2026-10-18

## Status
Accepted

## Context
A private mobile web experience is required under the `/henry` route without exposing sensitive administrative operations or forcing users on mobile devices to re-authenticate on every visit. The mobile Flutter APK continues to consume `/api/v1/*` read endpoints.

## Decision
Build a dedicated lightweight single-page mobile web client hosted directly by the Go backend under `/henry`. Protect this route with an Access Passphrase verified on the server. Set an `HttpOnly`, `SameSite=Strict` persistent Client Session cookie upon verification. Enforce a two-tier rate limiter with strict brute-force limits on the authentication endpoint and token-bucket limits on general traffic.

## Consequences
- The web client loads in under 100 KB on mobile cellular networks.
- The 256-character passphrase is never exposed in client JavaScript or localStorage.
- The existing Flutter mobile APK continues to function without configuration changes.
- Unauthenticated requests cannot read client assets or trigger protected actions.
