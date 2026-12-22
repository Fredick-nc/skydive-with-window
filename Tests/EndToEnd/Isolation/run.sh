#!/bin/bash
# Builds and runs the end-to-end test on an Intel CI Mac: run.sh <directory with vmlinuz and initrd>
set -eu
root="$(cd "$(dirname "$0")/../../.." && pwd)"
# macOS only lets an app come to the front, as this one must, when it lives in a bundle.
contents="$(mktemp -d)/EndToEnd.app/Contents"
mkdir -p "$contents/MacOS"
plutil -create xml1 "$contents/Info.plist"
plutil -insert CFBundleIdentifier -string io.github.fredick-nc.skydive-window.end-to-end "$contents/Info.plist"
plutil -insert CFBundleExecutable -string EndToEnd "$contents/Info.plist"
plutil -insert CFBundlePackageType -string APPL "$contents/Info.plist"
swiftc -o "$contents/MacOS/EndToEnd" \
  "$root/Sources/SkydiveWindow/Window/"{DesktopWindow,GuestScreen}.swift "$root/Tests/EndToEnd/Isolation/main.swift"
codesign --force --sign - --entitlements "$root/Resources/SkydiveWindow.entitlements" "$contents/.."
"$contents/MacOS/EndToEnd" "$1"
