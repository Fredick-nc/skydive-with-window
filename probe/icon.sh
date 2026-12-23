#!/bin/bash
# Temporary: why the icon service of GitHub's Macs crashes at every start.
set -uo pipefail
agent=gui/$(id -u)/com.apple.iconservices.iconservicesagent
swiftc -o /tmp/hands Tests/EndToEnd/hands.swift 2>/dev/null
cat > /tmp/icon.swift <<'S'
import AppKit
let start = Date(); let icon = NSWorkspace.shared.icon(forFile: CommandLine.arguments[1])
var frame = CGRect(x: 0, y: 0, width: 64, height: 64); let image = icon.cgImage(forProposedRect: &frame, context: nil, hints: nil)
print(image.map { "\($0.width)" } ?? "none", String(format: "after %.1f s", Date().timeIntervalSince(start)))
S
swiftc -o /tmp/icon /tmp/icon.swift
try() { /tmp/icon "$1" & local p=$!; for _ in $(seq 40); do kill -0 $p 2>/dev/null || return; sleep 0.5; done; echo "nothing after 20 s: $1"; kill $p; }
echo "### before"; launchctl print $agent | grep -E 'runs|state =|last exit|path|program'; try /System/Applications/Notes.app
echo "### crash reports"; ls -t ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports 2>/dev/null | head -20
f=$(ls -t ~/Library/Logs/DiagnosticReports/iconservicesagent*.ips /Library/Logs/DiagnosticReports/iconservicesagent*.ips 2>/dev/null | head -1); echo "$f"
[ -n "$f" ] && python3 - "$f" <<'P'
import json,sys
s=open(sys.argv[1]).read().split('\n',1); d=json.loads(s[1])
for k in ('exception','termination','asi','lastExceptionBacktrace','captureTime','procPath','userID'): 
    if k in d and k!='lastExceptionBacktrace': print(k, json.dumps(d[k])[:600])
im=d['usedImages']
def show(fr): 
    for x in fr[:26]: print('   ', im[x['imageIndex']].get('name'), x.get('symbol'), x.get('symbolLocation'))
if 'lastExceptionBacktrace' in d: print('exception thrown at'); show(d['lastExceptionBacktrace'])
for t in d['threads']:
    if t.get('triggered'): print('crashed thread'); show(t['frames'])
P
echo "### what it says"; sudo log show --last 6m --style compact --predicate 'process == "iconservicesagent"' 2>/dev/null | grep -v "^Timestamp" | grep -iE "error|fault| E | F |abort|exception|assert|denied|store|cache" | cut -c1-330 | tail -30
echo "### its files"; c=$(getconf DARWIN_USER_CACHE_DIR); ls -la@e "$c" | grep -iA3 icon; ls -la "$c/com.apple.iconservices" "$c/com.apple.iconservicesagent" 2>&1 | head -20; ls -la /Library/Caches | grep -i icon; sudo ls -la /Library/Caches/com.apple.iconservices.store 2>&1 | head; id -un; uptime
echo "### without its files"; launchctl kill KILL $agent 2>/dev/null; rm -rf "$c/com.apple.iconservices" "$c/com.apple.iconservicesagent"; sleep 2; launchctl kickstart $agent & sleep 5; launchctl print $agent | grep -E 'runs|state =|last exit'; try /System/Applications/Notes.app; try /System/Applications/Music.app
launchctl print $agent | grep -E 'runs|state =|last exit'
true
