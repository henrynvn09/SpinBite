#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/app"

echo "==> Building SpinBite Flutter Web release bundle..."
cd "$APP_DIR"
flutter build web --release --pwa-strategy=none --dart-define-from-file="../.env"

DIST_DIR="$APP_DIR/build/web"

if [ ! -f "$DIST_DIR/main.dart.js" ]; then
    echo "Error: $DIST_DIR/main.dart.js was not generated."
    exit 1
fi

echo "==> Post-processing web bundle for complete cache busting..."

# Rename main.dart.js to versioned asset
cp "$DIST_DIR/main.dart.js" "$DIST_DIR/main.spinbite_v10.dart.js"
if [ -f "$DIST_DIR/main.dart.js.map" ]; then
    cp "$DIST_DIR/main.dart.js.map" "$DIST_DIR/main.spinbite_v10.dart.js.map"
fi

# Create flutter_bootstrap_v10.js referencing the new versioned bundle with no service worker
sed -e 's/"mainJsPath":"main.dart.js"/"mainJsPath":"main.spinbite_v10.dart.js"/g' \
    -e 's/serviceWorkerSettings: {[[:space:]]*serviceWorkerVersion: "[^"]*"/serviceWorkerSettings: null/g' \
    "$DIST_DIR/flutter_bootstrap.js" > "$DIST_DIR/flutter_bootstrap_v10.js"

echo "==> Verifying web distribution files..."
ls -lh "$DIST_DIR/flutter_bootstrap_v10.js" "$DIST_DIR/main.spinbite_v10.dart.js" "$DIST_DIR/index.html"

echo "==> Restarting spinbite_api container..."
docker restart spinbite_api

echo "==> Build and deployment complete!"
