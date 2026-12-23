#!/bin/bash
# Temporary: see cursor.swift
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
mkdir -p /tmp/src; cp $(find Sources/DesktopLink -name '*.swift') /tmp/src/
python3 - <<'P'
p='/tmp/src/ScreenLogin.swift'; s=open(p).read()
def after(line, what):
    global s; assert line in s, line; s=s.replace(line, line+'\n        print("   step: '+what+' at \\(ProcessInfo.processInfo.systemUptime - started)"); fflush(stdout)',1)
after('_ = try socket.read(12)','greeted'); after('let key = try signIn(on: socket)','signed in')
after('let name = try socket.read(Int(try socket.readInteger(UInt32.self)))',r'\(size) name \([UInt8](name.prefix(8)))')
after('if flags.contains(.asksWhoseScreen) { try askForOwnSession(on: socket, key: key) }',r'has its session, asked \(flags.contains(.asksWhoseScreen))')
s=s.replace('answerLimit = 20','answerLimit = 90')
open(p,'w').write(s+'\nlet started = ProcessInfo.processInfo.systemUptime\n')
P
swiftc -O -parse-as-library -o /tmp/cursor probe/cursor.swift /tmp/src/*.swift 2>&1 | grep error: && exit 1
$here/prepare.sh >/dev/null 2>&1
agent_id="$(id -u skydive-window)"; shared="/Users/Shared/Skydive Shared"
sed 's/cghidEventTap/cgSessionEventTap/' $here/hands.swift > /tmp/hands.swift; swiftc -O -o "$shared/hands" /tmp/hands.swift 2>/dev/null
source $here/helpers.sh
sudo launchctl disable "user/$agent_id/io.github.fredick-nc.skydive-window.relay"
password="$(security find-generic-password -a skydive-window -w ci.keychain)"
/tmp/cursor "$password" 600 /tmp/first.png 0 > /tmp/first.log 2>&1 & first=$!; since=$SECONDS
until pgrep -u "$agent_id" -x Dock >/dev/null; do sleep 1; [ $SECONDS -lt 420 ] || { echo "no desktop"; cat /tmp/first.log; exit 1; }; done; echo "Dock after $((SECONDS - since)) s"; sleep 12
cat /tmp/first.log; kill $first
try() { # try <name> <wait> <encoding...>
  local name=$1; sleep $2; shift 2; echo "=== $name: $*"; rm -f /tmp/$name.png
  /tmp/cursor "$password" 11 /tmp/$name.png "$@" & local p=$!
  sleep 3; for at in "900 700" "1200 500" "400 400" "430 420"; do agent move $at; echo "      moved to $at, is at $(agent where)"; done
  sleep 9; kill $p 2>/dev/null && { echo "HANGS"; }; wait $p 2>/dev/null
  [ -f /tmp/$name.png ] && { sips -s format jpeg -Z 1000 /tmp/$name.png --out /tmp/$name.jpg >/dev/null 2>&1; echo "IMG $name $(base64 -i /tmp/$name.jpg | tr -d '\n')"; }
}
try plain 0 0; try apple 1 0 1104 1100; try standard 3 0 -239 -232 -314; as_agent_in_background note "$hands" note "$shared/note.txt"; try shapeonly 0 0 1104; try plain2 6 0; try standard2 0 0 -239
sudo log show --last 3m --style compact --predicate 'process == "screensharingd" or process == "ScreensharingAgent"' 2>/dev/null | grep -vE 'invalidat|xpc:|securityd|CoreFoundation|sqlite|\(Security\)|activating' | tail -20 | cut -c1-200
true
