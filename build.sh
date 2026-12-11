#!/bin/bash
# Builds XDR Boost.app into ./build
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/XDR Boost.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/XDRBoost" "$APP/Contents/MacOS/XDRBoost"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

echo "Built: $APP"
echo "Install: cp -R \"$APP\" /Applications/"
