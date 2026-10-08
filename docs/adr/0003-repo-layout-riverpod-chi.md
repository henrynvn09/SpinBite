# 3. Repository Layout and Technology Choices

Date: 2026-10-07

## Status
Accepted

## Context
SpinBite consists of a Flutter mobile client and a Go backend API querying the `crawl-menu` PostgreSQL datastore. We need clear conventions for repo organization, state management, and backend routing.

## Decision
1. **Repository Layout**:
   - `backend/`: Go module containing the REST API service (`go-chi/chi/v5` + `jackc/pgx/v5`).
   - `app/`: Flutter mobile project (`pubspec.yaml`, `lib/`, `test/`).
   - `docs/`: Product specs, ADRs, design system, and agent protocols.

2. **Flutter State Management**:
   - Use **Riverpod** (`flutter_riverpod`). Compile-safe, declarative, and ideal for caching REST endpoints, managing wheel candidate state, and reacting to dietary filter changes.

3. **Go Backend Architecture**:
   - Use **Chi router** (`go-chi/chi/v5`) with idiomatic `net/http` handlers and `jackc/pgx/v5` connection pooling.
   - Clean architecture: `cmd/server/main.go`, `internal/api/` (handlers & routing), `internal/db/` (queries & connection), `internal/models/` (domain entities).

## Consequences
- Predictable structure enabling independent testing and builds for both frontend and backend.
- High performance and minimal dependency bloat.
