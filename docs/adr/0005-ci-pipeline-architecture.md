# 5. CI/CD Pipeline Architecture and Multi-Stage Workflow

Date: 2026-10-08

## Status
Accepted

## Context
SpinBite is a monorepo consisting of:
1. `backend/`: Go REST API intended to run in a Docker container.
2. `app/`: Flutter mobile client.

We need an automated CI/CD pipeline that ensures code quality, runs tests, verifies Docker container builds for the backend, and validates Flutter builds without uploading or publishing APKs to GitHub Releases.

## Decision
1. **CI Technology**:
   - Use **GitHub Actions** (`.github/workflows/ci.yml`). Native, zero extra infrastructure, supports parallel jobs and caching.

2. **Backend Stages (Multi-Stage)**:
   - **Stage 1 (Test & Lint)**: Runs `go vet`, linter, and unit tests using interface mocks for fast execution.
   - **Stage 2 (Docker Build & Image Verification)**: Builds the container image using `docker/build-push-action` with Docker Buildx. Verifies multi-stage Dockerfile (`builder` -> minimal `distroless` or `alpine` scratch image). Does not push to public registry on PRs (or pushes to private GitHub Container Registry `ghcr.io` if tagged).

3. **Flutter App Stages**:
   - **Stage 1 (Analyze, Unit & Component Tests)**: Runs `flutter analyze` and `flutter test` executing both unit tests and component/widget tests (`testWidgets`) for UI elements (wheel widget, mode selector, modals).
   - **Stage 2 (Build Verification)**: Runs `flutter build apk --debug` to verify packaging without releasing or attaching the APK to GitHub Releases (local builds remain on developer machines).

4. **Triggers**:
   - Triggers on `push` and `pull_request` targeting `main`.

## Consequences
- Fast developer feedback (< 3 minutes).
- Backend container image is always guaranteed to build and be production-ready.
- No public APK distribution through GitHub releases; local packaging remains private.
