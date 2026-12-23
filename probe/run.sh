#!/bin/bash
# Temporary: can one Mac give an agent its own desktop through a second account?
cd "$(dirname "$0")"; PW=probe-1234; T=$RUNNER_TEMP
img() { [ -s "$1" ] && sips -s format jpeg -s formatOptions 45 -Z 1100 "$1" --out "$1.jpg" >/dev/null 2>&1 && echo "IMG $2 $(base64 -i "$1.jpg" | tr -d '\n')"; }
sw_vers
sudo sysadminctl -addUser skydive -fullName Skydive -password $PW 2>&1 | tail -3
sudo createhomedir -c -u skydive >/dev/null 2>&1; sudo -u skydive touch /Users/skydive/.skipbuddy; id skydive
swiftc -O pointer.swift -o /tmp/pointer && chmod 755 /tmp/pointer; python3 -m pip install -q --break-system-packages cryptography 2>&1 | tail -1
P=/Library/LaunchDaemons/local.skydive.desktop.plist
sys() { sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist; }
group() { sudo dseditgroup -o create -q com.apple.access_screensharing; sudo dseditgroup -o edit -a skydive -t user com.apple.access_screensharing; }
own() { sudo cp /System/Library/LaunchDaemons/com.apple.screensharing.plist $P; sudo plutil -replace Label -string local.skydive.desktop $P; sudo plutil -remove Disabled $P
  sudo plutil -replace Sockets -json "$1" $P; sudo launchctl bootstrap system $P; }
PORT=5900; W=$1; group
tcc() { for x in kTCCServicePostEvent kTCCServiceScreenCapture kTCCServiceAccessibility; do sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access(service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) values('$x','com.apple.screensharing.agent',0,2,4,1,'UNUSED',0)"; done; }
case $W in
  names) B=/System/Library/CoreServices/RemoteManagement/screensharingd.bundle/Contents/MacOS/screensharingd; strings $B | grep -iE 'service is active|listen|loopback|localhost|127\.0|5900|\.plist|isenabled|com\.apple\.(screensharing|RemoteDesktop|RemoteManagement)|session ?select|virtual ?display' | sort -u | head -90 | cut -c1-200
    A=$(find /System/Applications /System/Library/CoreServices -maxdepth 4 -name 'Screen Sharing.app' | head -1); echo "== $A"; plutil -p "$A/Contents/Info.plist" | grep -iE 'url|scheme|vnc|script|sdef' | head; ls "$A/Contents/Resources" | grep -iE 'sdef|intent'; strings "$A/Contents/MacOS/Screen Sharing" | grep -iE 'session|virtual|observe|control ?mode|localhost|loopback|own ?screen|defaults|console' | sort -u | head -120 | cut -c1-160; exit 0 ;;
  label) own '{"Listener":{"SockNodeName":"127.0.0.1","SockServiceName":"5900"}}' x; sudo launchctl bootout system/local.skydive.desktop; sudo plutil -replace Label -string com.apple.screensharing $P; sudo launchctl enable system/com.apple.screensharing; tcc; sudo launchctl bootstrap system $P; echo "same label $?"; sudo launchctl disable system/com.apple.screensharing ;;
  notcc) sys ;;
  *) tcc; sys ;;
esac
echo "bootstrap $?"; sleep 2; netstat -an | grep -E '\.590[01] '
dscl /Local/Default -authonly skydive $PW && echo "password ok"
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "select service,client,auth_value from access where client like '%screensharing%'"
echo "console: $(/tmp/pointer)"
cat > /tmp/both <<'B'
both() { U=$(id -u skydive); echo "agent:   $(sudo launchctl asuser $U sudo -u skydive /tmp/pointer 200 200)"; echo "console: $(/tmp/pointer)"; echo "console: $(/tmp/pointer 555 444)"; echo "agent:   $(sudo launchctl asuser $U sudo -u skydive /tmp/pointer)"; ps aux | grep -E 'WindowServer|loginwindow|Dock.app' | grep -v grep | cut -c1-140; }
both
B
if [ "$1" != client ]; then
  python3 relay.py & sleep 1; open "vnc://skydive:$PW@127.0.0.1:5901"; sleep 14; shot() { screencapture -x "$T/$1.png"; img "$T/$1.png" $1; }
  shot v1; /tmp/pointer 829 379 click; sleep 1; /tmp/pointer 1114 419 click; for i in 2 3 4 5; do sleep 11; shot v$i; done; bash /tmp/both
  sudo launchctl asuser $(id -u skydive) sudo -u skydive screencapture -x /tmp/in.png; img /tmp/in.png inside; shot v6
else
python3 - <<P1
import sys,time; sys.path.insert(0,'.')
from vnc import VNC
try:
    v=VNC(5900,'skydive','$PW'); time.sleep(2); v.frame('$T/a.png'); time.sleep(6); v.frame('$T/b.png')
    v.type('$PW'); v.key(0xff0d); time.sleep(20); v.frame('$T/c.png')
    import subprocess; subprocess.run(['bash','-c',open('/tmp/both').read()]); v.frame('$T/d.png')
except Exception as e: print('vnc failed',repr(e))
P1
fi
for f in a b c d; do img "$T/$f.png" $f; done
screencapture -x "$T/console.png"; img "$T/console.png" console
log show --last 3m --predicate 'process == "screensharingd"' --style compact 2>/dev/null | grep -viE 'securityd|cfprefs|CoreAnalytics|sqlite|private key|SecKey|SecTrust|xpc:connection|A  screensharingd' | sed -E 's/^[^ ]+ ([^ ]+) [A-Za-z]+ +screensharingd/\1 /' | sed -n '/viewer version/,$p' | head -90 | cut -c1-230
true
