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
for f in ScreensharingAgent screensharingd; do b=$(find /System/Library/CoreServices/RemoteManagement -name $f -type f | head -1); echo "$b:"; dyld_info -imports "$b" 2>/dev/null | grep -E '_(CGEvent|CGPost|CGWarp|CGS|SLS|SLE|SLP|IOHID|CGDisplayMove|CGAssociate|CGSession|CGSetLocal)' | awk '{print $2}' | sort -u | tr '\n' ' '; echo; done
as_agent_in_background app "$hands" app; sleep 4
for mode in session again screen annotated legacy both both-again; do
  echo; as_agent "$hands" run $mode 10 > /tmp/run; cat /tmp/run
  awk -v s="$(head -1 /tmp/run | cut -d' ' -f1)" '$1 >= s' "$shared/app.log" > /tmp/seen
  echo "$mode: $(grep -c 'CHOSE Two' /tmp/seen) of 10 chosen, $(grep -c SETTINGS /tmp/seen) times the Apple menu, exits: $(grep -oE 'EXITED at [-0-9,]+' /tmp/seen | sort | uniq -c | sort -rn | head -3 | tr '\n' ';') mine: $(/tmp/me where)"
done
cat /tmp/client.log
for f in /tmp/pics/*.jpg; do sips -Z 1400 $f >/dev/null 2>&1; echo "IMG $(basename $f .jpg) $(base64 -i $f | tr -d '\n')"; done
true
