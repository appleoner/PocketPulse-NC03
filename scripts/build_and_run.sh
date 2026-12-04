#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
PROJECT_DIR="$(pwd)"
APP_BUNDLE="$PROJECT_DIR/dist/PocketPulse.app"
ICONSET_DIR="$PROJECT_DIR/.build/AppIcon.iconset"

echo "🛑 清理旧版本进程..."
pkill -9 -x PocketPulse 2>/dev/null || true

echo "🚀 [1/4] 正在编译 PocketPulse v1.6.0 (Universal arm64 + x86_64)..."
BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
swift build -c release --arch arm64 --arch x86_64

echo "🎨 [2/4] 正在生成 macOS 高清毛玻璃程序坞图标 (AppIcon.icns)..."
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"
swift "$PROJECT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"
iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

echo "📦 [3/4] 正在封装并本地签名 PocketPulse.app..."
cp "$BIN_PATH/PocketPulse" "$APP_BUNDLE/Contents/MacOS/PocketPulse"
chmod +x "$APP_BUNDLE/Contents/MacOS/PocketPulse"

cat > "$APP_BUNDLE/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>PocketPulse</string>
    <key>CFBundleIdentifier</key>
    <string>com.pocketpulse.nc03</string>
    <key>CFBundleName</key>
    <string>PocketPulse</string>
    <key>CFBundleDisplayName</key>
    <string>PocketPulse</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.6.0</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>PocketPulse 需要直连 192.168.0.1 读取 HYBRID Wi-Fi 5G NC03 的实时信号、电量与流量统计。</string>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
        <key>NSAllowsArbitraryLoads</key>
        <true/>
    </dict>
</dict>
</plist>
PLIST

touch "$APP_BUNDLE"
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

if [[ -n "${NC03_PASSWORD:-}" ]]; then
    echo "🔐 正在配置 NC03 安全登录凭据..."
    SUPPORT_DIR="$HOME/Library/Application Support/PocketPulse"
    mkdir -p "$SUPPORT_DIR"
    printf "%s" "$NC03_PASSWORD" | base64 > "$SUPPORT_DIR/.nc03_auth_token"
    chmod 600 "$SUPPORT_DIR/.nc03_auth_token"
fi

echo "✨ [4/4] 启动 PocketPulse v1.6.0！"
open -n "$APP_BUNDLE"
