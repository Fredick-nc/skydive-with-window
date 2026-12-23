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
cp -R Resources/AppIcon.icns Resources/zh-Hans.lproj Resources/Setup/ "$app/Contents/Resources/"

# Ad hoc is enough to run locally. The Accessibility permission belongs to the signature, so it has to be given
# again after every build.
codesign --force --sign - "$app"
echo "Built $app"
