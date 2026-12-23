#!/bin/bash
# Temporary: can one Mac give an agent its own desktop through a second account?
cd "$(dirname "$0")"; lim() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }; PW=probe-1234; T=$RUNNER_TEMP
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
  direct|port) [ $W = port ] && PORT=5901; own "{\"Listener\":{\"SockNodeName\":\"127.0.0.1\",\"SockServiceName\":\"$PORT\"}}" 2>/dev/null; sudo launchctl bootout system/local.skydive.desktop; sudo plutil -replace Label -string com.apple.screensharing $P; sudo launchctl enable system/com.apple.screensharing; tcc; sudo launchctl bootstrap system $P; echo "same label $?"; sudo launchctl disable system/com.apple.screensharing ;;
  firewall) sys; IP=$(ipconfig getifaddr en0); for a in 127.0.0.1 $IP; do nc -z -G 3 $a 5900 && echo "before: $a open"; done
    printf 'block return in quick proto tcp from any to ! 127.0.0.1 port 5900\nblock return in quick proto tcp from any to any port 3283\n' | sudo pfctl -a com.apple/skydive-window -f - 2>&1 | grep -v ALTQ; sudo pfctl -E 2>&1 | tail -2; sudo pfctl -a com.apple/skydive-window -sr 2>/dev/null; sudo pfctl -sr 2>/dev/null
    for a in 127.0.0.1 $IP ::1; do nc -z -G 3 $a 5900 && echo "after: $a open" || echo "after: $a closed"; done; exit 0 ;;
  notcc|client-notcc) sys ;;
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
sed -i "" "s#sudo -u skydive /tmp#sudo -u skydive perl -e 'alarm 8; exec @ARGV' /tmp#" /tmp/both
if [ "${1%-*}" != client ]; then
  shot() { screencapture -x "$T/$1.png"; img "$T/$1.png" $1; }
  ui() { lim 8 osascript -e "tell application \"System Events\" to tell process \"Screen Sharing\" to $1" 2>&1; }
  inside() { sudo launchctl asuser $(id -u skydive) sudo -u skydive perl -e 'alarm 10; exec @ARGV' "$@"; }
  open "vnc://skydive:$PW@127.0.0.1:$PORT"
  for i in $(seq 1 60); do sleep 1; ui 'get name of buttons of window 1' | grep -q Connect && break; done; echo "asked after ${i}s"; ui 'get entire contents of window 1' | tr ',' '\n' | head -20; shot v1
  ui 'click radio button 2 of radio group 1 of window 1'; sleep 1; shot v2; ui 'click button "Connect" of window 1'
  for i in $(seq 1 60); do sleep 1; pgrep -u skydive Dock >/dev/null && break; done; echo "desktop after ${i}s"; shot v3; sleep 15; shot v4; ui 'get {name, position, size} of windows'
  bash /tmp/both; inside screencapture -x /tmp/in1.png; img /tmp/in1.png in1
  ui 'set value of attribute "AXMinimized" of window 1 to true'; sleep 2; shot v5; echo "minimised: $(inside /tmp/pointer 300 310) / $(/tmp/pointer)"; inside open -a TextEdit; sleep 4; inside screencapture -x /tmp/in2.png; img /tmp/in2.png in2
  osascript -e 'quit app "Screen Sharing"'; sleep 4; echo "viewer closed: $(inside /tmp/pointer 400 410) / $(/tmp/pointer)"; inside screencapture -x /tmp/in3.png; img /tmp/in3.png in3; shot v6; pgrep -lu skydive | wc -l
else
python3 - <<P1
import sys,time; sys.path.insert(0,'.')
from vnc import VNC
try:
    v=VNC(5900,'skydive','$PW'); time.sleep(2); v.frame('$T/a.png'); time.sleep(6); v.frame('$T/b.png')
    v.type('$PW'); v.key(0xff0d); time.sleep(20); v.frame('$T/c.png')
    import subprocess; subprocess.run(['bash','/tmp/both'],timeout=60); v.frame('$T/d.png')
except Exception as e: print('vnc failed',repr(e))
P1
fi
for f in a b c d; do img "$T/$f.png" $f; done
lim 10 screencapture -x "$T/console.png"; img "$T/console.png" console
log show --last 3m --predicate 'process == "screensharingd"' --style compact 2>/dev/null | grep -viE 'securityd|cfprefs|CoreAnalytics|sqlite|private key|SecKey|SecTrust|xpc:connection|A  screensharingd' | sed -E 's/^[^ ]+ ([^ ]+) [A-Za-z]+ +screensharingd/\1 /' | sed -n '/viewer version/,$p' | head -90 | cut -c1-230
true
