#!/bin/bash
# Temporary: see path.swift
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
$here/prepare.sh >/dev/null 2>&1; shared="/Users/Shared/Skydive Shared"
swiftc -O -o "$shared/hands" probe/path.swift 2>&1 | grep error: && exit 1
swiftc -O -parse-as-library -o /tmp/client probe/client.swift $(find Sources/DesktopLink -name '*.swift') 2>&1 | grep error: && exit 1
source $here/helpers.sh; swiftc -O -o "$shared/stage" probe/stage.swift 2>/dev/null; sudo launchctl disable "user/$agent_id/io.github.fredick-nc.skydive-window.relay"
/tmp/client "$(security find-generic-password -a skydive-window -w ci.keychain)" 700 /tmp 0 > /tmp/client.log 2>&1 &
until pgrep -u "$agent_id" -x Dock >/dev/null; do sleep 1; [ $SECONDS -lt 420 ] || { echo "no desktop"; cat /tmp/client.log; exit 1; }; done; sleep 25
"$hands" guard "$agent_id" & as_agent_in_background relay "$hands" relay
as_agent_in_background plan "$shared/stage" editor plan; as_agent_in_background listen "$hands" listen; sleep 4
run() { echo; echo "##### $1: $2 $3,$4"; "$hands" strategy $1; as_agent "$hands" act $2 $3 $4 > /tmp/run; cat /tmp/run "$shared/listen.log" "$shared/relay.log" | awk -v s="$(head -1 /tmp/run | cut -d' ' -f1)" '$1 >= s' | sort -s -n -k1,1 | sed -n '/moved:/,$p'; }
for s in none before after around later fresh warp before after; do run $s hid 466 290; run $s hid 1100 300; done
true
