#!/bin/bash
# Turning the desktop off and removing it leaves nothing behind.
#
# usage: leaving.sh    (last: the account is gone afterwards)
set -euo pipefail
source "$(dirname "$0")/helpers.sh"

echo "--- Turn off"
in_app() { osascript -e "tell application \"System Events\" to tell process \"Skydive Window\" to $1"; }
in_app 'set frontmost to true'
IFS=', ' read -r x y < <(in_app 'get position of menu bar item "Desktop" of menu bar 1')
me click $((x + 10)) $((y + 10)); sleep 1
me type "Turn"; me press 36; sleep 2 # chooses "Turn Off…"
for _ in $(seq 30); do in_app 'click button "Turn Off" of window 1' >/dev/null 2>&1 && break; sleep 1; done
for _ in $(seq 30); do pgrep -u "$agent_id" -x Dock >/dev/null || break; sleep 1; done
check "the agent is logged out" "$(pgrep -u "$agent_id" -x Dock || echo out)" out
check "and the app still runs" "$(pgrep -u "$(id -u)" -x SkydiveWindow >/dev/null && echo yes)" yes

echo "--- Remove"
echo no | npm_command uninstall >/dev/null
check "nothing happens without a yes" "$(id -u skydive-window)" "$agent_id"
echo yes | npm_command uninstall
check "the account is gone" "$(id -u skydive-window 2>/dev/null || echo gone)" gone
check "with its files" "$(sudo ls /Users/skydive-window 2>/dev/null || echo gone)" gone
check "and its password" "$(security find-generic-password -a skydive-window 2>/dev/null || echo gone)" gone
check "and what was installed for it" "$(ls -d "/Applications/Skydive Window.app" "/Library/Application Support/Skydive Window" "/Library/LaunchDaemons/io.github.fredick-nc.skydive-window.firewall.plist" 2>/dev/null || echo gone)" gone
check "the firewall rules too" "$(sudo pfctl -a com.apple/skydive-window -s rules 2>/dev/null | wc -l | tr -d ' ')" 0
not_needed="$(dirname "$0")/../../Resources/Setup/not-needed.txt"
switched_off() { sudo plutil -p "/var/db/com.apple.xpc.launchd/disabled.$agent_id.plist" | grep -E '=> (1|true)' | grep -cFf "$not_needed" || true; }
for _ in $(seq 90); do [ "$(switched_off)" = 0 ] && break; sleep 1; done # macOS writes it down one by one
check "nothing stays switched off for the next account" "$(switched_off)" 0
check "the shared folder stays" "$(ls -d "$shared")" "$shared"

[ $failures = 0 ] || exit 1
