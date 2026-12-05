#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
PROJECT_DIR="$(pwd)"
IOS_DIR="$PROJECT_DIR/ios"
DIST_DIR="$PROJECT_DIR/dist"
BUILD_OUT="$IOS_DIR/build/ipa"
PAYLOAD_DIR="$IOS_DIR/build/Payload"
VERSION="1.7.0"
IPA_PATH="$DIST_DIR/PocketPulse-NC03-iOS-v${VERSION}.ipa"

if command -v xcodegen >/dev/null 2>&1; then
    echo "🛠  [1/4] Regenerating PocketPulseIOS.xcodeproj..."
    (cd "$IOS_DIR" && xcodegen generate >/dev/null)
fi

echo "🚀 [2/4] Building unsigned arm64 iOS Release binary..."
rm -rf "$BUILD_OUT" "$PAYLOAD_DIR"
xcodebuild \
    -project "$IOS_DIR/PocketPulseIOS.xcodeproj" \
    -scheme PocketPulseIOS \
    -configuration Release \
    -sdk iphoneos \
    ARCHS=arm64 \
    ONLY_ACTIVE_ARCH=NO \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO \
    DEVELOPMENT_TEAM="" \
    SYMROOT="$BUILD_OUT" \
    build >/dev/null

APP_SRC="$BUILD_OUT/Release-iphoneos/PocketPulse.app"
if [[ ! -d "$APP_SRC" ]]; then
    echo "❌ Missing built app at $APP_SRC" >&2
    exit 1
fi

echo "📦 [3/4] Stripping dev signatures and packaging clean sideloadable IPA..."
mkdir -p "$PAYLOAD_DIR" "$DIST_DIR"
cp -R "$APP_SRC" "$PAYLOAD_DIR/PocketPulse.app"
rm -rf "$PAYLOAD_DIR/PocketPulse.app/_CodeSignature"
rm -f "$PAYLOAD_DIR/PocketPulse.app/embedded.mobileprovision"

rm -f "$IPA_PATH"
(cd "$IOS_DIR/build" && zip -qry "$IPA_PATH" Payload)

rm -rf "$PAYLOAD_DIR"
echo "✨ [4/4] Packaged IPA:"
ls -lh "$IPA_PATH"
shasum -a 256 "$IPA_PATH"
