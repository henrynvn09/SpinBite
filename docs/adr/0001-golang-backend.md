# 1. Golang Backend for SpinBite API

Date: 2026-10-07

## Status
Accepted

## Context
The Flutter client needs access to restaurant, menu, and dish data ingested by the `crawl-menu` pipeline in PostgreSQL. The backend needs to be fast, lightweight, and cleanly separated from the mobile client.

## Decision
Build the SpinBite API service in Go (Golang) using standard idiomatic Go and a fast routing library (e.g., `chi` or `fiber`/`gin`). The Go service will directly read from the `crawl_menu` PostgreSQL database and expose clean JSON endpoints for:
- Cuisines listing (`/api/cuisines`)
- Dishes discovery & random selection (`/api/dishes`)
- Restaurants listing & ratings (`/api/restaurants`)
- Dietary filtering

## Consequences
- Fast cold-start and low resource footprint.
- Clean decoupling between the data layer and Flutter UI.
- Flutter communicates with Go over standard HTTP/REST.
