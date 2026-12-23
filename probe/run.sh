#!/bin/bash
# Temporary: can one Mac give an agent its own desktop through a second account?
cd "$(dirname "$0")"; PW=probe-1234; T=$RUNNER_TEMP
img() { [ -s "$1" ] && sips -s format jpeg -s formatOptions 45 -Z 1100 "$1" --out "$1.jpg" >/dev/null 2>&1 && echo "IMG $2 $(base64 -i "$1.jpg" | tr -d '\n')"; }
sw_vers; csrutil status; plutil -p /System/Library/LaunchDaemons/com.apple.screensharing.plist
sudo sysadminctl -addUser skydive -fullName Skydive -password $PW 2>&1 | tail -3
sudo createhomedir -c -u skydive 2>&1 | tail -1; sudo -u skydive touch /Users/skydive/.skipbuddy; id skydive
swiftc -O pointer.swift -o /tmp/pointer && chmod 755 /tmp/pointer; python3 -m pip install -q --break-system-packages cryptography 2>&1 | tail -1
P=/Library/LaunchDaemons/local.skydive.desktop.plist
case "$1" in
  system) PORT=5900; sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist ;;
  own|both) PORT=5901
    sudo cp /System/Library/LaunchDaemons/com.apple.screensharing.plist $P
    sudo plutil -replace Label -string local.skydive.desktop $P; sudo plutil -remove Disabled $P
    [ "$1" = both ] && { sudo plutil -remove MachServices $P; sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist; }
    sudo plutil -replace Sockets -json '{"Listener":{"SockNodeName":"127.0.0.1","SockServiceName":"5901"}}' $P
    sudo launchctl bootstrap system $P ;;
esac
echo "bootstrap $?"; sleep 2; netstat -an | grep -E '\.590[01] '
echo "console: $(/tmp/pointer)"
python3 - <<P1
import sys,time; sys.path.insert(0,'.')
from vnc import VNC
try:
    v=VNC($PORT,'skydive','$PW'); time.sleep(3); v.frame('$T/a.png'); time.sleep(6); v.frame('$T/b.png')
    v.type('$PW'); v.key(0xff0d); time.sleep(25); v.frame('$T/c.png'); time.sleep(15); v.frame('$T/d.png')
    import subprocess; print(subprocess.run('ps aux | grep -E "WindowServer|loginwindow|Dock.app" | grep -v grep; U=\$(id -u skydive); echo agent: \$(sudo launchctl asuser \$U sudo -u skydive /tmp/pointer 200 200); echo console: \$(/tmp/pointer); echo agent: \$(sudo launchctl asuser \$U sudo -u skydive /tmp/pointer 300 320); echo console: \$(/tmp/pointer 555 444); echo agent: \$(sudo launchctl asuser \$U sudo -u skydive /tmp/pointer); echo console: \$(/tmp/pointer)',shell=True,capture_output=True,text=True))
except Exception as e: print('vnc failed',repr(e))
P1
for f in a b c d; do img "$T/$f.png" $f; done
screencapture -x "$T/console.png"; img "$T/console.png" console
log show --last 3m --predicate 'process == "screensharingd"' --style compact 2>/dev/null | grep -vE 'cfprefsd|MDSStatic|CFPrefs|CSSM|storagemgr|SecKey|Retrieve User' | head -${LINES_MAX:-45} | cut -c1-260
ls -t /Library/Logs/DiagnosticReports 2>/dev/null | head -5
true
