#!/bin/bash
# Temporary. Runs as root, outside the console session, so it can still report if that session goes away.
O=/tmp/out; mkdir -p $O; cd "$(dirname "$0")"; export HOME=/var/root PATH=/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin
. /tmp/probe.env; PW=probe-1234; U=$(id -u skydive); C=$(id -u runner)
lim() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
in_agent() { lim 10 launchctl asuser $U sudo -u skydive "$@"; }; on_console() { lim 10 launchctl asuser $C sudo -u runner "$@"; }
state() { { date +%T; ps axo user,pid,etime,comm | grep -E 'WindowServer|loginwindow|Dock$|Finder$|Runner|screensharing|Setup Assistant' | grep -v grep; ls -t /Library/Logs/DiagnosticReports | head -4
  echo "agent   $(in_agent /tmp/pointer 2>&1)"; echo "console $(on_console /tmp/pointer 2>&1)"; } > $O/state-$1.txt 2>&1; }
both() { { echo "agent moves:   $(in_agent /tmp/pointer 200 200)"; echo "console then:  $(on_console /tmp/pointer)"; echo "console moves: $(on_console /tmp/pointer 555 444)"; echo "agent then:    $(in_agent /tmp/pointer)"; } > $O/both-$1.txt 2>&1; in_agent screencapture -x /tmp/in-$1.png && mv /tmp/in-$1.png $O/; on_console screencapture -x /tmp/con-$1.png && mv /tmp/con-$1.png $O/; }
send() { ARTIFACT="$NAME-$1" lim 25 node "$NODE_DIR/send.js" > /tmp/send.log 2>&1; }
state 0; send 0
"$PY" -u client.py $PW $O > $O/client.txt 2>&1 &
for i in 1 2 3 4 5 6; do sleep 9; state $i; [ $i = 3 -o $i = 5 ] && both $i
  [ $i = 2 ] && log show --last 1m --style compact --predicate 'process == "screensharingd" OR ((process == "WindowServer" OR process == "loginwindow" OR process == "ScreensharingAgent") AND messageType >= 16)' 2>/dev/null | grep -viE 'securityd|sqlite|cfprefs|bytes|available|xpc:' | tail -250 | cut -c1-260 > $O/log.txt
  send $i; done
for f in $(ls -t /Library/Logs/DiagnosticReports/*.ips 2>/dev/null | head -3); do head -c 6000 "$f" > $O/crash-$(basename "$f").txt; done; send end
