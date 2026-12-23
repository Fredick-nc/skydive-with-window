#!/bin/bash
# Temporary: see jump.swift.    usage: jump.sh loop|quiet
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
$here/prepare.sh >/dev/null 2>&1
[ "$1" = loop ] || pkill -f 'while sleep 5; do launchctl kickstart'
source $here/helpers.sh
jump="$shared/freefall/app/build/freefall-client"; mkdir -p "$(dirname "$jump")" # a path that has the permissions
swiftc -O -o "$jump" probe/jump.swift 2>&1 | grep error: && exit 1
open "/Applications/Skydive Window.app"; await_desktop
as_agent_in_background note "$hands" note "$shared/note.txt"; sleep 3; open -a Finder; sleep 1
as_agent_in_background watch "$jump" watch; sleep 2
echo "### as in the test"; for _ in 1 2 3; do
  agent click 400 400; (for step in $(seq 40); do "$hands" move $((300 + step * 10)) 600; done) &
  agent type "你好 Skydive"; wait $!; echo "at $(agent where)"; done
for run in "click 100" "type 60" "click 100" "type 60"; do echo "### $run"; as_agent "$jump" run $run; done
echo "### type while the person moves"; "$hands" sweep 600 900 60 & as_agent "$jump" run type 60; wait $!
echo "### what happened"; cat "$shared/watch.log"; ps -o pid,comm -u "$agent_id" | grep -iE 'SkydiveWindow|WindowServer|loginwindow|screensharing|hands|freefall'
true
