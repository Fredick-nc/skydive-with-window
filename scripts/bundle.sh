#!/bin/sh
# Builds "build/Skydive Window.app", signed for this Mac. Needs only the Command Line Tools.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --product SkydiveWindow
binary="$(swift build -c release --show-bin-path)/SkydiveWindow"

app="build/Skydive Window.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/zh-Hans.lproj Resources/Guest/ "$app/Contents/Resources/"

# The virtualization entitlement only takes effect on a signed app. Ad hoc is enough to run locally.
codesign --force --sign - --entitlements Resources/SkydiveWindow.entitlements "$app"
echo "Built $app"
