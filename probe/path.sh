#!/bin/bash
# Temporary: see path.swift
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
$here/prepare.sh >/dev/null 2>&1; shared="/Users/Shared/Skydive Shared"
swiftc -O -o "$shared/hands" probe/path.swift 2>&1 | grep error: && exit 1
source $here/helpers.sh; swiftc -O -o "$shared/stage" probe/stage.swift 2>/dev/null
open "/Applications/Skydive Window.app"; await_desktop; sleep 15
as_agent_in_background plan "$shared/stage" editor plan; as_agent_in_background listen "$hands" listen; sleep 4
run() { echo; echo "##### $1: $2 $3,$4"; as_agent "$hands" act $2 $3 $4 > /tmp/run; cat /tmp/run "$shared/listen.log" | awk -v s="$(head -1 /tmp/run | cut -d' ' -f1)" '$1 >= s' | sort -s -n -k1,1; }
for way in hid session; do run checkbox $way 466 290; run "empty part of the window" $way 1100 300; run text $way 700 660; run wallpaper $way 200 700; done
probe/leaving.sh
true
