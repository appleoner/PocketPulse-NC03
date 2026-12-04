#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
PROJECT_DIR="$(pwd)"
APP_BUNDLE="$PROJECT_DIR/dist/PocketPulse.app"
VERSION="$(defaults read "$APP_BUNDLE/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "1.6.0")"
DMG_NAME="PocketPulse-NC03-v${VERSION}.dmg"
DMG_PATH="$PROJECT_DIR/dist/$DMG_NAME"
STAGING_DIR="$PROJECT_DIR/.build/dmg_staging"

if [[ ! -d "$APP_BUNDLE" ]]; then
    echo "❌ Missing $APP_BUNDLE — run ./scripts/build_and_run.sh first." >&2
    exit 1
fi

rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"

cp -R "$APP_BUNDLE" "$STAGING_DIR/PocketPulse.app"
ln -s /Applications "$STAGING_DIR/Applications"

echo "💿 Packaging Universal macOS DMG ($DMG_NAME)..."
hdiutil create \
    -volname "PocketPulse NC03 v${VERSION}" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null

rm -rf "$STAGING_DIR"
ls -lh "$DMG_PATH"
shasum -a 256 "$DMG_PATH"
