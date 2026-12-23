#!/bin/bash
# Temporary: do dialogs appear at once without the icon service?
set -uo pipefail
name=com.apple.iconservices.iconservicesagent; agent=gui/$(id -u)/$name
cat > /tmp/dialog.swift <<'S'
import AppKit
let start = Date(); let app = NSApplication.shared; app.setActivationPolicy(.regular)
let alert = NSAlert(); alert.messageText = "Turn off?"; alert.addButton(withTitle: "Turn Off"); alert.alertStyle = .warning
let timer = Timer(timeInterval: 0.1, repeats: true) { _ in if alert.window.isVisible { print(String(format: "dialog after %.1f s", Date().timeIntervalSince(start))); exit(0) } }
RunLoop.main.add(timer, forMode: .common); RunLoop.main.add(timer, forMode: .modalPanel)
app.activate(ignoringOtherApps: true); alert.runModal()
S
swiftc -o /tmp/dialog /tmp/dialog.swift 2>&1 | grep error:
try() { /tmp/dialog & local p=$!; for _ in $(seq $1); do kill -0 $p 2>/dev/null || return; sleep 0.5; done; echo "no dialog after $(($1 / 2)) s"; kill $p; }
state() { launchctl print $agent 2>&1 | grep -E 'runs|^	state =|ould not' | tr '\n' ' '; echo; }
csrutil status; echo "### with it"; state; try 40
echo "### without it"; launchctl bootout $agent; echo "bootout: $?"; state; for _ in 1 2 3 4 5; do try 80; done; state
sleep 60; echo "### a minute later"; state; try 80; try 80
echo "### disabled for others"; sudo launchctl disable "user/$(id -u)/$name"; echo "disable: $?"; launchctl print-disabled user/$(id -u) | grep icon
true
