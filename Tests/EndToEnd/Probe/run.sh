#!/bin/bash
cd "$(dirname "$0")"; : >/tmp/probe.log; a=/tmp/Probe.app/Contents; mkdir -p $a/MacOS
plutil -create xml1 $a/Info.plist; plutil -insert CFBundleIdentifier -string x.probe $a/Info.plist; plutil -insert CFBundleExecutable -string Probe $a/Info.plist; plutil -insert CFBundlePackageType -string APPL $a/Info.plist
swiftc -o $a/MacOS/Probe main.swift || exit 1; codesign -f -s - /tmp/Probe.app
$a/MacOS/Probe direct; sleep 1; open -W -n /tmp/Probe.app; sleep 1; ($a/MacOS/Probe reopened & sleep 1; open /tmp/Probe.app; wait)
cat /tmp/probe.log
launchctl managername; id -un; stat -f %Su /dev/console; pmset -g | grep -i sleep
ioreg -n Root -d1 -a | grep -A1 -i "lock"
