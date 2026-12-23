#!/bin/sh
# Builds "build/Skydive Window.app". Needs only the Command Line Tools.
#
# usage: bundle.sh [arm64] [x86_64]    the kinds of Mac it is for, by default this one
set -eu
cd "$(dirname "$0")/.."
[ $# -gt 0 ] || set -- "$(uname -m)"

app="build/Skydive Window.app"
program="$app/Contents/MacOS/SkydiveWindow"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
for kind in "$@"; do
  swift build -c release --product SkydiveWindow --arch "$kind"
  built="$(swift build -c release --arch "$kind" --show-bin-path)/SkydiveWindow"
  if [ -f "$program" ]; then lipo -create "$program" "$built" -output "$program"; else cp "$built" "$program"; fi
done
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/AppIcon.icns Resources/zh-Hans.lproj Resources/Setup/ "$app/Contents/Resources/"

# Ad hoc is enough for an app that no browser has downloaded. The Accessibility permission belongs to the signature,
# so it has to be given again after every build.
codesign --force --sign - "$app"
echo "Built $app for $*"
