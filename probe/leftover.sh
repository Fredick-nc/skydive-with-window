#!/bin/bash
# Temporary: when does macOS write down that a service is switched on again?
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd; list=Resources/Setup/not-needed.txt
off() { sudo plutil -p "/var/db/com.apple.xpc.launchd/disabled.$1.plist" 2>&1 | grep -E '=> (1|true)' | grep -cFf $list; }
told() { sudo launchctl print-disabled "user/$1" 2>&1 | grep -E '=> (disabled|true)' | grep -cFf $list; }
state() { echo "$1: file $(off "$2") launchd $(told "$2") written $(sudo stat -f %Sm -t %T "/var/db/com.apple.xpc.launchd/disabled.$2.plist" 2>&1) now $(date +%T)"; }
switch() { while read -r s; do sudo launchctl "$1" "user/$2/$s" </dev/null || echo "$1 $s: $?"; done <$list; }

echo "### an account that never logged in"
sudo sysadminctl -addUser leftover -password "x$RANDOM$RANDOM" >/dev/null 2>&1; id=$(id -u leftover)
switch disable "$id"; state "switched off" "$id"; sleep 3; state "3 s later" "$id"
switch enable "$id"; state "switched on" "$id"; for _ in 1 2 3 4; do sleep 3; state "3 s later" "$id"; done
switch disable "$id"; switch enable "$id"; sudo sysadminctl -deleteUser leftover >/dev/null 2>&1; state "removed at once" "$id"; sleep 10; state "10 s later" "$id"

echo "### the agent's, logged in"
$here/prepare.sh >/dev/null 2>&1; source $here/helpers.sh
open "/Applications/Skydive Window.app"; await_desktop
state "logged in" "$agent_id"
osascript -e 'quit app "Skydive Window"'
sudo launchctl bootout "gui/$agent_id"; echo "bootout $?"; state "logged out" "$agent_id"
switch enable "$agent_id"; state "switched on" "$agent_id"; for _ in 1 2 3; do sleep 3; state "3 s later" "$agent_id"; done
sudo sysadminctl -deleteUser skydive-window >/dev/null 2>&1; state "removed" "$agent_id"
for _ in 1 2 3; do sleep 5; state "5 s later" "$agent_id"; done
switch enable "$agent_id"; state "switched on once more" "$agent_id"; sleep 5; state "5 s later" "$agent_id"
sudo ls -lO /var/db/com.apple.xpc.launchd/
true
