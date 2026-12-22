#!/bin/sh
# Not an XCTest, because the framework only answers a program signed with the virtualization entitlement.
set -eu
cd "$(dirname "$0")/../../.."

swift build --target DesktopVM
build="$(swift build --show-bin-path)"
check="$(mktemp -d)/check"
swiftc -o "$check" -I "$build/Modules" Tests/EndToEnd/Saving/main.swift "$build"/DesktopVM.build/*.o "$build"/DesktopCore.build/*.o
codesign --force --sign - --entitlements Resources/SkydiveWindow.entitlements "$check"
"$check"
