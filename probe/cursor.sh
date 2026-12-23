#!/bin/bash
# Temporary: see cursor.swift
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
swiftc -parse-as-library -o /tmp/cursor probe/cursor.swift $(find Sources/DesktopLink -name '*.swift') 2>&1 | grep error: && exit 1
$here/prepare.sh >/dev/null 2>&1
agent_id="$(id -u skydive-window)"; shared="/Users/Shared/Skydive Shared"
sed 's/cghidEventTap/cgSessionEventTap/' $here/hands.swift > /tmp/hands.swift; swiftc -O -o "$shared/hands" /tmp/hands.swift 2>/dev/null
source $here/helpers.sh
sudo launchctl disable "user/$agent_id/io.github.fredick-nc.skydive-window.relay"
password="$(security find-generic-password -a skydive-window -w ci.keychain)"
/tmp/cursor "$password" 600 /tmp/first.png 0 > /tmp/first.log 2>&1 & first=$!
until pgrep -u "$agent_id" -x Dock >/dev/null; do sleep 1; [ $SECONDS -lt 420 ] || { echo "no desktop"; cat /tmp/first.log; exit 1; }; done; sleep 15
kill $first; cat /tmp/first.log
as_agent_in_background note "$hands" note "$shared/note.txt"; sleep 3
try() { # try <name> <encoding...>
  local name=$1; shift; echo "=== $name: $*"
  /tmp/cursor "$password" 11 /tmp/$name.png "$@" & local p=$!
  sleep 3; for at in "900 700" "1200 500" "400 400" "430 420"; do agent move $at; echo "      moved to $at, is at $(agent where)"; done
  wait $p; sips -s format jpeg -Z 1000 /tmp/$name.png --out /tmp/$name.jpg >/dev/null 2>&1; echo "IMG $name $(base64 -i /tmp/$name.jpg | tr -d '\n')"
}
try plain 0; try apple 0 1104 1100; try standard 0 -239 -232 -314; try shapeonly 0 1104
true
