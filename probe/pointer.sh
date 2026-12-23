#!/bin/bash
# Temporary: see pointer.swift and client.swift
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
swiftc -O -parse-as-library -o /tmp/client probe/client.swift $(find Sources/DesktopLink -name '*.swift') 2>&1 | grep error: && exit 1
$here/prepare.sh >/dev/null 2>&1
agent_id="$(id -u skydive-window)"; shared="/Users/Shared/Skydive Shared"
swiftc -O -o "$shared/hands" probe/pointer.swift 2>&1 | grep error: && exit 1
source $here/helpers.sh; swiftc -O -o /tmp/me $here/hands.swift 2>/dev/null
sudo launchctl disable "user/$agent_id/io.github.fredick-nc.skydive-window.relay"
password="$(security find-generic-password -a skydive-window -w ci.keychain)"; mkdir -p /tmp/pics
connect() { /tmp/client "$password" 600 /tmp/pics 0 >> /tmp/client.log 2>&1 & client=$!; }
/tmp/me move 1500 900 # does the session begin where the person's pointer is?
connect; since=$SECONDS
until pgrep -u "$agent_id" -x Dock >/dev/null; do sleep 1; [ $SECONDS -lt 420 ] || { echo "no desktop"; cat /tmp/client.log; exit 1; }; done; echo "Dock after $((SECONDS - since)) s"; sleep 15
kill $client; sleep 1; connect; sleep 30 # a silent login is retried after the limit
/tmp/me move 1111 777; echo "mine: $(/tmp/me where)"
report() { # report <name>
  awk -v s="$(head -1 /tmp/run | cut -d' ' -f1)" '$1 >= s' "$1" | grep -vE 'entered|EXITED|moves$' | sort -s -n -k1,1 - <(grep -vE 'after a click|===' /tmp/run) > /tmp/seen
  awk -v name="$2" '/ try [0-9]+$/{if(t!=""&&!ok){bad++; print "  FAILED " t} t="";n++;ok=0} {l=$0; sub(/^[0-9.]+ +/,"",l); sub("app: ","",l); t=t " | " substr($1,length($1)-5) " " l; if(l~/CHOSE Two/)ok=1} END{if(!ok){bad++; print "  FAILED " t} print name ": " n-bad " of " n}' /tmp/seen
}
"$hands" app > /tmp/mine.log 2>&1 & mine=$!; sleep 4
"$hands" run session 60 > /tmp/run; report /tmp/mine.log "on the person's desktop"; kill $mine
as_agent_in_background app "$hands" app; sleep 4
as_agent "$hands" run session 60 > /tmp/run; report "$shared/app.log" "on the agent's desktop"
as_agent_in_background cover "$hands" cover; sleep 2
as_agent "$hands" run cover 60 > /tmp/run; report "$shared/app.log" "with the corner covered"
true
