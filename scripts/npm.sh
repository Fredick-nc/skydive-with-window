#!/bin/sh
# Packs the app for npm as "build/skydive-window.tgz", built for both kinds of Mac, so that nobody has to compile it.
set -eu
cd "$(dirname "$0")/.."

scripts/bundle.sh arm64 x86_64
package=build/npm
rm -rf "$package"
mkdir -p "$package"
cp npm/package.json npm/skydive-window.js README.md LICENSE "$package/"
cp -R "build/Skydive Window.app" "$package/"

version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
cd "$package"
npm pkg set "version=$version"
mv "$(npm pack --silent)" ../skydive-window.tgz
echo "Packed build/skydive-window.tgz, version $version"
