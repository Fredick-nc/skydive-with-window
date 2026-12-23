#!/bin/bash
# Two people at one Mac: checks on a real macOS that the person and the agent do not get in each other's way.
# Everything is real but the hands: the installed app, the second account, both desktops and both pointers.
#
# usage: run.sh    (after prepare.sh)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/agent.sh"
hands="$shared/hands"
note="$shared/note.txt"
swiftc -O -o "$hands" "$here/hands.swift"

failures=0
check() { # check <what> <actual> <expected>
  if [ "$2" = "$3" ]; then echo "ok      $1"; else echo "FAILED  $1: [$2] instead of [$3]"; failures=$((failures + 1)); fi
}
me() { "$hands" "$@"; sleep 0.3; }
agent() { as_agent "$hands" "$@"; }
content() { sleep 0.5; cat "$note" 2>/dev/null || true; }
look_away() { open -a Finder; sleep 1; }

open "/Applications/Skydive Window.app"
await_desktop
as_agent_in_background note "$hands" note "$note"
sleep 3
look_away

echo "--- Side by side"
me move 111 112
agent move 700 710
check "the agent moves its own pointer" "$(agent where)" "700 710"
check "yours stays where it was" "$(me where)" "111 112"
agent move 720 730 hid
check "the same through IOHIDPostEvent" "$(agent where)" "720 730"
check "and yours still stays" "$(me where)" "111 112"
me move 211 212
check "your pointer moves" "$(me where)" "211 212"
check "the agent's stays where it was" "$(agent where)" "720 730"

agent click 400 400
(for step in $(seq 40); do "$hands" move $((300 + step * 10)) 600; done) &
agent type "你好 Skydive"
wait $!
check "it types on its desktop while you use your mouse" "$(content)" "你好 Skydive"
check "and your pointer is where you left it" "$(me where)" "700 600"

echo "--- Out of sight"
open "/Applications/Skydive Window.app"; sleep 1
me press 46 cmd # ⌘M
sleep 2
check "the window is minimized" "$(me window)" ""
agent type " works on"
check "the agent works on" "$(content)" "你好 Skydive works on"

echo "--- Watching and taking control"
open "/Applications/Skydive Window.app"; sleep 2
before="$(agent where)"
me picture move 900 500
me picture click 1000 500
check "a hand passing over the window does not reach the agent" "$(agent where)" "$before"
me picture click 1200 300 2 # takes control
me picture click 400 400
me press 14 cmd # ⌘E does nothing, and has to do nothing over there rather than here
me type "!"
check "in control, your mouse and keyboard work over there" "$(content)" "你好 Skydive works on!"
look_away
me type "?"
check "looking away hands back" "$(content)" "你好 Skydive works on!"

echo "--- Leaving"
osascript -e 'quit app "Skydive Window"'
sleep 1
check "without the app the agent's programs are stopped" "$(state_of note)" T
check "but not closed" "$(content)" "你好 Skydive works on!"
open "/Applications/Skydive Window.app"
await_desktop
check "they go on when it is back" "$(state_of note)" S
pkill -9 -x SkydiveWindow -U "$(id -u)"
sleep 1
check "even after a crash nothing of the agent's runs unguarded" "$(state_of note)" T
open "/Applications/Skydive Window.app"
await_desktop

echo "--- Reachable from this Mac only"
address="$(ipconfig getifaddr en0 || ipconfig getifaddr en1)"
check "Screen Sharing answers here" "$(nc -z 127.0.0.1 5900 2>/dev/null && echo yes)" yes
check "but not on the network" "$(nc -z -G 3 "$address" 5900 2>/dev/null || echo no)" no

[ $failures = 0 ] || exit 1
