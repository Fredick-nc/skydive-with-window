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
swiftc -o /tmp/plainalert /tmp/alert.swift 2>/dev/null; stack() { sample $1 1 -file /tmp/sample.txt >/dev/null 2>&1; sed -n '/Call graph/,/Total number/p' /tmp/sample.txt | sed -E 's/^[ +!:|]*//' | grep -n '' | sed -n '1,400p' | grep -A60 'NSAlert init\|runModal' | cut -c1-170 | head -${2:-60}; }
/tmp/plainalert > /tmp/answer & plain=$!
for s in 3 10 30 60; do sleep $s; echo "a plain alert, $s s later:"; /tmp/windows plainalert; done; shot plain; stack $plain; echo "icons:"; ps -axo pid,state,etime,comm | grep -iE 'icon|coreui|MTLCompiler' | grep -v grep
kill $plain
cat > /tmp/image.swift <<'S'
import AppKit
let from = Date(); func say(_ s: String) { print(String(format: "%.1f ", Date().timeIntervalSince(from)) + s); fflush(stdout) }
_ = NSApplication.shared
say("symbol \(NSImage(systemSymbolName: "eye", accessibilityDescription: nil)!.size)"); say("caution \(NSImage(named: NSImage.cautionName)!.size)"); say("icon \(NSImage(named: NSImage.applicationIconName)!.size)"); say("alert \(NSAlert().messageText)")
S
swiftc -o /tmp/image /tmp/image.swift 2>/dev/null; /tmp/image & image=$!; sleep 40; kill $image 2>/dev/null
true
