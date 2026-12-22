#!/bin/bash
cd "$(dirname "$0")"; a=/tmp/Probe.app/Contents; mkdir -p $a/MacOS
plutil -create xml1 $a/Info.plist; plutil -insert CFBundleIdentifier -string x.probe $a/Info.plist; plutil -insert CFBundleExecutable -string Probe $a/Info.plist; plutil -insert CFBundlePackageType -string APPL $a/Info.plist
swiftc -o $a/MacOS/Probe main.swift || exit 1; codesign -f -s - /tmp/Probe.app
for how in swallow activate force hittest ignoring; do open -a Finder; sleep 1; $a/MacOS/Probe $how; done
