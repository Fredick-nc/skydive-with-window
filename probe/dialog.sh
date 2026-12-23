#!/bin/bash
# Temporary: why does no dialog appear on macOS 26?
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
$here/prepare.sh >/dev/null 2>&1; source $here/helpers.sh
shot() { screencapture -x /tmp/$1.png; sips -s format jpeg -Z 1400 /tmp/$1.png --out /tmp/$1.jpg >/dev/null 2>&1; echo "IMG $1 $(base64 -i /tmp/$1.jpg | tr -d '\n')"; }
in_app() { osascript -e "tell application \"System Events\" to tell process \"Skydive Window\" to $1" 2>&1; }
cat > /tmp/windows.swift <<'S'
import AppKit
for w in CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as! [[String: Any]] where (w[kCGWindowOwnerName as String] as? String ?? "").contains(CommandLine.arguments[1]) {
    let b = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
    if b.width > 60, b.height > 60 { print("   window \(w[kCGWindowNumber as String]!) layer \(w[kCGWindowLayer as String]!) \(b) onscreen \(w[kCGWindowIsOnscreen as String] ?? 0) alpha \(w[kCGWindowAlpha as String]!)") }
}
S
swiftc -o /tmp/windows /tmp/windows.swift 2>/dev/null
cat > /tmp/alert.swift <<'S'
import AppKit
let app = NSApplication.shared; app.setActivationPolicy(.regular); app.finishLaunching(); app.activate(ignoringOtherApps: true)
let a = NSAlert(); a.messageText = "A plain alert"; a.addButton(withTitle: "Cancel"); a.addButton(withTitle: "Do it"); print(a.runModal().rawValue)
S
swiftc -o /tmp/plainalert /tmp/alert.swift 2>/dev/null; /tmp/plainalert & plain=$!; sleep 4; echo "a plain alert:"; /tmp/windows plainalert; shot plain; kill $plain
open "/Applications/Skydive Window.app"; sleep 6; echo "before:"; /tmp/windows Skydive; echo "AX: [$(in_app 'get name of windows')]"
choose() { IFS=', ' read -r x y < <(in_app 'get position of menu bar item "Desktop" of menu bar 1'); me click $((x + 10)) $((y + 10)); sleep 1; me type "$1"; sleep 0.3; me press 36; }
choose First; for s in 2 6; do sleep $s; echo "First Steps, after $s more s:"; /tmp/windows Skydive; echo "AX: [$(in_app 'get name of windows')] [$(in_app 'get name of buttons of window 1')]"; shot first$s; done
sample SkydiveWindow 1 -file /tmp/sample.txt >/dev/null 2>&1; sed -n '/Call graph/,/^    [0-9]* Thread_[0-9]*  *[^m]*$/p' /tmp/sample.txt | grep -v '^$' | head -60 | cut -c1-200
me press 36; sleep 2; echo "after Return:"; /tmp/windows Skydive; echo "AX: [$(in_app 'get name of windows')]"; shot closed
true
