# SpinBite

SpinBite is a mobile culinary decision app that ends dinner debate paralysis.
It combines live restaurant menu data from `crawl-menu` with an interactive roulette wheel.

https://github.com/user-attachments/assets/382def0d-fc58-4e07-9a47-9bd70db33732



## Product Demo

A complete 22-second launch video is available in [brag-output/brag.mp4](brag-output/brag.mp4).
The video showcases live screen capture recorded on device.

1. **Location & Filter.** Select cuisines and live GPS distance radius. Filter thousands of local dishes in milliseconds.
2. **The Roulette Spin.** Tap SPIN to engage realistic acceleration and deceleration physics. The wheel lands on a winning dish with celebratory confetti.
3. **Instant Navigation.** One tap opens Google Maps with the exact address, hours, photos, and direct driving directions.

## Architecture

SpinBite uses a clean layered architecture.

```
SpinBite/
├── app/                  # Flutter mobile and web client
│   ├── lib/              # UI widgets, providers, and domain models
│   └── test/             # Unit and integration widget tests
├── backend/              # Go REST API service
│   ├── cmd/server/       # HTTP server entrypoint
│   └── internal/         # Database, configuration, and endpoint handlers
├── brag-output/          # Launch video, poster, and promotional assets
├── docs/                 # Architecture Decision Records and design specs
└── scripts/              # Build and utility automations
```

### Mobile & Web Client (`app/`)
- Built with Flutter 3 and Dart.
- State management powered by Flutter Riverpod.
- Sensors and haptics integration for tactile wheel interactions.
- Device geolocation with strict GPS enforcement.
- Responsive layout supporting both mobile web and native Android builds.

### Backend Service (`backend/`)
- Written in Go.
- Uses PostgreSQL with PostGIS for spatial radius calculations.
- Enforces strict parameter validation, sanitization, and JSON error contracts.
- Connects directly to the `crawl-menu` database network.

## Quickstart

### Prerequisites
- Docker and Docker Compose.
- Go 1.23 or newer.
- Flutter SDK 3.13 or newer.
- Running instance of `crawl_menu_db` on port 5432 or 5433.

### 1. Environment Setup
Copy the example environment file.
```bash
cp .env.example .env
```

### 2. Run Backend with Docker
Ensure the `crawl-menu_default` Docker network exists. Then start the API service.
```bash
docker compose up -d
```
The server will bind to `http://localhost:8080`.

### 3. Run Mobile App
Navigate to the `app` directory and launch the Flutter development server.
```bash
cd app
flutter pub get
flutter run -d chrome
```

### 4. Build Release Android APK
SpinBite targets release Android builds.
```bash
cd app
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ../spinbite-release.apk
cp build/app/outputs/flutter-apk/app-release.apk ~/syncthing/sync-all/spinbite-release.apk
```
Release artifacts automatically sync to connected test devices via Syncthing.

### 5. Production & Cloudflare Tunnel Deployment
For production deployment, Colima setup, Cloudflare Tunnel ingress, and domain migration runbooks, see [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).
