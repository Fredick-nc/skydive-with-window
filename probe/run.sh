#!/bin/bash
# Temporary: does a second account's desktop on the same Mac have a pointer of its own?
cd "$(dirname "$0")"; PW=probe-1234; T=/tmp/out; mkdir -p $T; chmod 777 $T; lim() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
img() { [ -s "$1" ] && sips -s format jpeg -s formatOptions 40 -Z 1000 "$1" --out "$1.jpg" >/dev/null 2>&1 && echo "IMG $2 $(base64 -i "$1.jpg" | tr -d '\n')"; }
sw_vers -productVersion; uname -m; ls /Library/LaunchAgents /Library/LaunchDaemons ~/Library/LaunchAgents; ps -o user,ppid,command -p $PPID | cut -c1-200
sudo sysadminctl -addUser skydive -fullName Skydive -password $PW 2>&1 | tail -1; sudo createhomedir -c -u skydive >/dev/null 2>&1; sudo -u skydive touch /Users/skydive/.skipbuddy; U=$(id -u skydive)
for f in /Library/LaunchAgents/*.plist; do l=$(plutil -extract Label raw "$f"); for d in gui user; do sudo launchctl disable $d/$U/$l; done; echo "off for skydive: $l"; done
swiftc -O pointer.swift -o /tmp/pointer && chmod 755 /tmp/pointer; python3 -m pip install -q --break-system-packages cryptography 2>&1 | tail -1
sudo dseditgroup -o create -q com.apple.access_screensharing; sudo dseditgroup -o edit -a skydive -t user com.apple.access_screensharing
for x in kTCCServicePostEvent kTCCServiceScreenCapture kTCCServiceAccessibility; do for c in "'com.apple.screensharing.agent',0" "'/tmp/pointer',1" "'/usr/sbin/screencapture',1"; do sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access(service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) values('$x',$c,2,4,1,'UNUSED',0)"; done; done
sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist
cat > /tmp/as-agent <<'A'
#!/bin/bash
# run a command as a process of the agent's own login session, the way launchd starts its apps
n=local.probe.$RANDOM; f=/tmp/$n.plist; o=/tmp/out/$n; { echo '<?xml version="1.0"?><plist version="1.0"><dict><key>Label</key><string>'$n'</string><key>RunAtLoad</key><true/><key>StandardOutPath</key><string>'$o'</string><key>StandardErrorPath</key><string>'$o'</string><key>ProgramArguments</key><array>'; for a; do echo "<string>$a</string>"; done; echo '</array></dict></plist>'; } > $f
sudo chown root:wheel $f; sudo launchctl bootstrap gui/$(id -u skydive) $f 2>&1; sleep 1.6; cat $o; sudo launchctl bootout gui/$(id -u skydive)/$n 2>/dev/null; true
A
chmod +x /tmp/as-agent
cat > /tmp/both <<'B'
echo "1 $(/tmp/as-agent /tmp/pointer)"; echo "  $(/tmp/pointer)"
echo "2 $(/tmp/as-agent /tmp/pointer hid 200 210)"; echo "  $(/tmp/pointer)"
echo "3 $(/tmp/as-agent /tmp/pointer session 300 310)"; echo "  $(/tmp/pointer)"
echo "4 $(/tmp/pointer hid 555 444)"; echo "  $(/tmp/as-agent /tmp/pointer)"
B
cat > /tmp/client.py <<P
import sys, time, subprocess; sys.path.insert(0, '$PWD')
from vnc import VNC
v = VNC(5900, 'skydive', '$PW'); say = lambda *a: print(time.strftime('%T'), *a, flush=True)
time.sleep(4); v.frame('$T/a.png'); v.type('$PW'); v.key(0xff0d); say('typed')
for i in range(12):
    time.sleep(4); r = subprocess.run('pgrep -lu skydive | wc -l; pgrep -u skydive Dock', shell=True, capture_output=True, text=True).stdout.split(); say('processes, Dock', r)
    if len(r) > 1: break
time.sleep(8); v.frame('$T/b.png'); say(subprocess.run(['bash', '/tmp/both'], capture_output=True, text=True, timeout=60).stdout); v.frame('$T/c.png')
v.click(700, 500); time.sleep(1); say(subprocess.run('echo "after a click in the window at 700,500: $(/tmp/as-agent /tmp/pointer)"; /tmp/pointer', shell=True, capture_output=True, text=True, timeout=20).stdout); v.frame('$T/d.png')
P
lim 200 python3 -u /tmp/client.py; lim 10 /tmp/as-agent /usr/sbin/screencapture -x $T/inside.png; lim 10 screencapture -x $T/console.png
for f in a b c d inside console; do img $T/$f.png $f; done; ls -t /Library/Logs/DiagnosticReports | head -5
true
