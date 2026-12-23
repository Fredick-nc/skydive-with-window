#!/bin/bash
# Temporary: why does the test not find the dialog of "Turn Off…" on macOS 26?
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
$here/prepare.sh >/dev/null 2>&1; source $here/helpers.sh
shot() { screencapture -x /tmp/$1.png; sips -s format jpeg -Z 1400 /tmp/$1.png --out /tmp/$1.jpg >/dev/null 2>&1; echo "IMG $1 $(base64 -i /tmp/$1.jpg | tr -d '\n')"; }
open "/Applications/Skydive Window.app"; await_desktop; sleep 5
in_app() { osascript -e "tell application \"System Events\" to tell process \"Skydive Window\" to $1" 2>&1; }
look() { echo "$1: windows [$(in_app 'get name of windows')] front [$(in_app 'get frontmost')] buttons [$(in_app 'get name of buttons of window 1')] own window [$(me window)]"; shot $1; }
look start
in_app 'set frontmost to true'; sleep 1; look front
IFS=', ' read -r x y < <(in_app 'get position of menu bar item "Desktop" of menu bar 1'); echo "menu at $x $y"
me click $((x + 10)) $((y + 10)); sleep 1; look menu
me type "Turn"; sleep 0.5; shot typed; me press 36; sleep 2; look dialog
in_app 'click button "Turn Off" of window 1'; sleep 1; look after
for i in $(seq 20); do pgrep -u "$agent_id" -x Dock >/dev/null || { echo "out after $i s"; break; }; sleep 1; done; look end
true
