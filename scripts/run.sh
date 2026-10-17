#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/app"

if [ ! -f "$APP_DIR/.env" ]; then
    echo "Error: $APP_DIR/.env file not found."
    echo "Copy $APP_DIR/.env.example to $APP_DIR/.env and set your API_BASE_URL."
    exit 1
fi

echo "==> Running SpinBite with compile-time environment flags..."
cd "$APP_DIR"
flutter run --dart-define-from-file=.env "$@"

