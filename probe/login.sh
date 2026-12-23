#!/bin/bash
# Temporary: why does the agent's account not log in on macOS 26?
set -uo pipefail
cd "$(dirname "$0")/.."; S=Resources/Setup/create-desktop.sh
case "$1" in
nolock) sed -i '' '/sysadminctl -screenLock/d' $S;;
bare) sed -i '' '/sysadminctl -screenLock/d; /defaults -currentHost/d; /as_agent ln -sfn/d' $S;;
esac
make install >/dev/null 2>&1; Tests/EndToEnd/prepare.sh 2>&1 | tail -3
start=$(date '+%F %T'); open "/Applications/Skydive Window.app"; b=$SECONDS; u=$(id -u skydive-window)
until pgrep -u $u -x Dock >/dev/null || [ $((SECONDS-b)) -gt 200 ]; do sleep 2; done; echo "RESULT $1: Dock '$(pgrep -u $u -x Dock)' after $((SECONDS-b)) s"
sleep 10; ps -o pid,stat,etime,comm -u $u | head -20
sample "$(pgrep -u "$(id -u)" -x SkydiveWindow)" 1 -file /tmp/s.txt >/dev/null 2>&1; grep -nE 'Thread_|ScreenLogin|LocalSocket|InputLink|DesktopSession' /tmp/s.txt | head -30
sudo log show --start "$start" --style compact --predicate '(process == "screensharingd" || process == "loginwindow" || process == "SessionLogoutd" || process == "sessionlogoutd" || process == "opendirectoryd" && eventMessage CONTAINS "skydive") && !(eventMessage CONTAINS "activating connection")' 2>/dev/null | grep -vE 'invalidat|xpc:' | cut -c1-230 | awk 'NR<=170'
true
