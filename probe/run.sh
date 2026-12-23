#!/bin/bash
# Temporary: does a second account's desktop on the same Mac have a pointer of its own?
cd "$(dirname "$0")"; PW=probe-1234; T=/tmp/out; mkdir -p $T; chmod 777 $T; lim() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
img() { [ -s "$1" ] && sips -s format jpeg -s formatOptions 40 -Z 1000 "$1" --out "$1.jpg" >/dev/null 2>&1 && echo "IMG $2 $(base64 -i "$1.jpg" | tr -d '\n')"; }
sw_vers -productVersion; uname -m; 
sudo sysadminctl -addUser skydive -fullName Skydive -password $PW 2>&1 | tail -1; sudo createhomedir -c -u skydive >/dev/null 2>&1; sudo -u skydive touch /Users/skydive/.skipbuddy; U=$(id -u skydive)
for f in /Library/LaunchAgents/*.plist; do l=$(plutil -extract Label raw "$f"); sudo launchctl disable user/$U/$l; done
swiftc -O pointer.swift -o /tmp/p && sudo install -m 755 /tmp/p /usr/local/bin/probe-pointer; python3 -m pip install -q --break-system-packages cryptography 2>&1 | tail -1
sudo dseditgroup -o create -q com.apple.access_screensharing; sudo dseditgroup -o edit -a skydive -t user com.apple.access_screensharing
for x in kTCCServicePostEvent kTCCServiceScreenCapture kTCCServiceAccessibility; do for c in "'com.apple.screensharing.agent',0" "'/usr/local/bin/probe-pointer',1" "'/usr/sbin/screencapture',1"; do sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access(service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) values('$x',$c,2,4,1,'UNUSED',0)"; done; done
sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist
cat > /tmp/as-agent <<'A'
#!/bin/bash
# run a command as a process of the agent's own login session, the way launchd starts its apps
n=local.probe.$RANDOM; f=/tmp/$n.plist; o=/tmp/out/$n; { echo '<?xml version="1.0"?><plist version="1.0"><dict><key>Label</key><string>'$n'</string><key>RunAtLoad</key><true/><key>ProcessType</key><string>Interactive</string><key>StandardOutPath</key><string>'$o'</string><key>StandardErrorPath</key><string>'$o'</string><key>ProgramArguments</key><array>'; for a; do echo "<string>$a</string>"; done; echo '</array></dict></plist>'; } > $f
sudo chown root:wheel $f; sudo launchctl bootstrap gui/$(id -u skydive) $f 2>&1; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do sleep .5; [ -s $o ] && break; done; sleep .7; cat $o 2>/dev/null || { echo NOTHING; sudo launchctl print gui/$(id -u skydive)/$n 2>&1 | grep -E 'state|exit|runs|error' | tr '\n' ' '; }; sudo launchctl bootout gui/$(id -u skydive)/$n 2>/dev/null; true
A
chmod +x /tmp/as-agent
cat > /tmp/both <<'B'
A="/tmp/as-agent /usr/local/bin/probe-pointer"; C=/usr/local/bin/probe-pointer
echo "1 $($A)"; echo "  $($C)"
echo "2 $($A hid 200 210)"; echo "  $($C)"
echo "3 $($A session 300 310)"; echo "  $($C)"
echo "4 $($A warp 320 330)"; echo "  $($C)"
echo "5 $($C hid 555 444)"; echo "  $($A)"
$C guard 7 > /tmp/guard.txt 2>&1 & sleep 1.5
echo "6 guard at the console: $($A hid 700 710)"; echo "  $($C)"; wait; cat /tmp/guard.txt
$A forward 14 > /tmp/guard2.txt 2>&1 & sleep 3
echo "7 forward in the agent's session: $($A hid 720 730)"; echo "  $($C)"; echo "  $($A)"; echo "8 $($C hid 640 650)"; echo "  $($A)"; wait; cat /tmp/guard2.txt; cat /tmp/out/local.probe.* | grep guard
B
cat > /tmp/client.py <<P
import sys, time, subprocess; sys.path.insert(0, '$PWD')
from vnc import VNC
say = lambda *a: print(time.strftime('%T'), *a, flush=True); sh = lambda c, t=60: say(subprocess.run(c, shell=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=t).stdout)
for n in range(4):
    try: v = VNC(5900, 'skydive', '$PW'); break
    except Exception as e: say('again', repr(e)); time.sleep(3)
say('in')
for i in range(20):
    time.sleep(4); r = subprocess.run('pgrep -u skydive Dock', shell=True, capture_output=True, text=True).stdout.split()
    if r: break
sh('echo "Dock $r";'); time.sleep(6)
A = '/tmp/as-agent /usr/local/bin/probe-pointer'
v.watch(24, '$T/v1.png')
v.s.close(); time.sleep(5); sh(f'echo "after closing: $({A}) $(pgrep -u skydive Dock)"'.replace('$(', '\$('))
v = VNC(5900, 'skydive', '$PW'); say('back'); sh(f'{A}; pgrep -u skydive Dock'); v.watch(12, '$T/v2.png')
P
lim 220 python3 -u /tmp/client.py; img $T/v1.png v1; img $T/v2.png v2
log show --last 4m --style compact --predicate 'process == "screensharingd" OR process == "ScreensharingAgent"' 2>/dev/null | grep -iE 'captur|stream|display|TCC|permission|frame' | grep -viE 'bytes|sqlite' | tail -60 | cut -c1-230
true
