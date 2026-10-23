#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/app"

MODE="${1:-release}"

if [ ! -f "$ROOT_DIR/.env" ]; then
    echo "Error: $ROOT_DIR/.env file not found."
    echo "Copy $ROOT_DIR/.env.example to $ROOT_DIR/.env and set your API_BASE_URL."
    exit 1
fi

echo "==> Building SpinBite Android APK in mode: $MODE..."
cd "$APP_DIR"
flutter build apk "--$MODE" --dart-define-from-file="../.env"

APK_SOURCE="build/app/outputs/flutter-apk/app-$MODE.apk"
TARGET_NAME="spinbite-$MODE.apk"

echo "==> Copying APK to root directory as $TARGET_NAME..."
cp "$APK_SOURCE" "$ROOT_DIR/$TARGET_NAME"

SYNCTHING_DIR="$HOME/syncthing"
SYNC_ALL_DIR="$SYNCTHING_DIR/sync-all"

if [ -d "$SYNC_ALL_DIR" ]; then
    echo "==> Syncing APK to default destination: $SYNC_ALL_DIR/$TARGET_NAME..."
    cp "$ROOT_DIR/$TARGET_NAME" "$SYNC_ALL_DIR/$TARGET_NAME"
fi

if [ -d "$SYNCTHING_DIR" ]; then
    echo "==> Syncing APK to fallback destination: $SYNCTHING_DIR/$TARGET_NAME..."
    cp "$ROOT_DIR/$TARGET_NAME" "$SYNCTHING_DIR/$TARGET_NAME"
fi
echo "==> APK successfully synced to Syncthing."

echo "==> Build complete: $ROOT_DIR/$TARGET_NAME"

