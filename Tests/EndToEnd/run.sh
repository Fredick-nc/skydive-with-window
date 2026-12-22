#!/bin/sh
# Builds and runs the end-to-end test on an Intel CI Mac: run.sh <directory with vmlinuz and initrd>
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd)"
binary="$(mktemp -d)/EndToEnd"
swiftc -o "$binary" "$root/Sources/SkydiveWindow/Window/DesktopWindow.swift" "$root/Tests/EndToEnd/main.swift"
codesign --force --sign - --entitlements "$root/Resources/SkydiveWindow.entitlements" "$binary"
"$binary" "$1"
