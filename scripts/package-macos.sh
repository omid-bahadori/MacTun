#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/.build/release"
APP_DIR="$ROOT/dist/MacTun.app"

cd "$ROOT"
swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BUILD_DIR/MacTun" "$APP_DIR/Contents/MacOS/MacTun"
chmod 755 "$APP_DIR/Contents/MacOS/MacTun"

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleDisplayName</key><string>MacTun</string>
  <key>CFBundleExecutable</key><string>MacTun</string>
  <key>CFBundleIdentifier</key><string>com.mactun.client</string>
  <key>CFBundleName</key><string>MacTun</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

# Allows the artifact to open locally. It is not notarization or developer signing.
codesign --force --deep --sign - "$APP_DIR"
mkdir -p "$ROOT/dist"
ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ROOT/dist/MacTun-macos.zip"
