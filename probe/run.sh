#!/bin/bash
# Temporary: does a second account's desktop on the same Mac have a pointer of its own?
cd "$(dirname "$0")"; PW=probe-1234; T=/tmp/out; mkdir -p $T; chmod 777 $T; lim() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
img() { [ -s "$1" ] && sips -s format jpeg -s formatOptions 40 -Z 1000 "$1" --out "$1.jpg" >/dev/null 2>&1 && echo "IMG $2 $(base64 -i "$1.jpg" | tr -d '\n')"; }
sw_vers -productVersion; uname -m; 
sudo sysadminctl -addUser skydive -fullName Skydive -password $PW 2>&1 | tail -1; sudo createhomedir -c -u skydive >/dev/null 2>&1; sudo -u skydive touch /Users/skydive/.skipbuddy; U=$(id -u skydive)
for f in /Library/LaunchAgents/*.plist; do l=$(plutil -extract Label raw "$f"); sudo launchctl disable user/$U/$l; done
swiftc -O pointer.swift -o /tmp/p && sudo install -m 755 /tmp/p /usr/local/bin/probe-pointer; swiftc -O chain.swift -o /tmp/c && sudo install -m 755 /tmp/c /usr/local/bin/probe-chain; python3 -m pip install -q --break-system-packages cryptography 2>&1 | tail -1
sudo dseditgroup -o create -q com.apple.access_screensharing; sudo dseditgroup -o edit -a skydive -t user com.apple.access_screensharing
for x in kTCCServicePostEvent kTCCServiceScreenCapture kTCCServiceAccessibility kTCCServiceListenEvent; do for c in "'com.apple.screensharing.agent',0" "'/usr/local/bin/probe-pointer',1" "'/usr/local/bin/probe-chain',1" "'/usr/sbin/screencapture',1"; do sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access(service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) values('$x',$c,2,4,1,'UNUSED',0)"; done; done
sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist
cat > /tmp/as-agent <<'A'
#!/bin/bash
# run a command as a process of the agent's own login session, the way launchd starts its apps
n=local.probe.$RANDOM; f=/tmp/$n.plist; o=/tmp/out/$n; { echo '<?xml version="1.0"?><plist version="1.0"><dict><key>Label</key><string>'$n'</string><key>RunAtLoad</key><true/><key>ProcessType</key><string>Interactive</string><key>StandardOutPath</key><string>'$o'</string><key>StandardErrorPath</key><string>'$o'</string><key>ProgramArguments</key><array>'; for a; do echo "<string>$a</string>"; done; echo '</array></dict></plist>'; } > $f
sudo chown root:wheel $f; sudo launchctl bootstrap gui/$(id -u skydive) $f 2>&1; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do sleep .5; [ -s $o ] && break; done; case "$2" in listen|relay) sleep $3;; act) sleep 2;; *) sleep .7;; esac; cat $o 2>/dev/null || { echo NOTHING; sudo launchctl print gui/$(id -u skydive)/$n 2>&1 | grep -E 'state|exit|runs|error' | tr '\n' ' '; }; sudo launchctl bootout gui/$(id -u skydive)/$n 2>/dev/null; true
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
cat > /tmp/chain <<'B'
C=/usr/local/bin/probe-chain; A="/tmp/as-agent $C"; U=$(id -u skydive)
echo "== iohid with the guard"; $C guard 7 $U > /tmp/g.txt 2>&1 & sleep 1.5; echo "user at $($C at)"; $A iohid 333 222; echo "user at $($C at)"; wait; cat /tmp/g.txt
echo "== secure input at the console, guard alive"
$A listen 13 > /tmp/heard.txt 2>&1 & 
$A relay 13 keep > /tmp/relay.txt 2>&1 & sleep 3
$C guard 8 $U > /tmp/g.txt 2>&1 & $C secure 7 > /tmp/s.txt 2>&1 & sleep 2; $A act; wait; grep -a "type=" /tmp/g.txt; cat /tmp/s.txt
echo "== memory"; top -l 1 -U skydive -stats pid,mem,command -n 400 | awk '$1 ~ /^[0-9]+$/ {v=$2; u=substr(v,length(v)); n=v+0; if(u=="K")n/=1024; if(u=="G")n*=1024; s+=n; c++} END{print c, "programs", s, "MB footprint"}'; vm_stat | head -8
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
p = subprocess.Popen(['/tmp/as-agent', '/usr/local/bin/probe-chain', 'listen', '7'], stdout=subprocess.PIPE, text=True); time.sleep(3); v.point(610, 611); v.point(620, 621); v.click(620, 621); v.key(0x61); say('typed through screen sharing', p.communicate()[0])
sh('bash /tmp/chain', 150)
P
lim 260 python3 -u /tmp/client.py
true
