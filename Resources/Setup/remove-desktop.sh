#!/bin/sh
# Removes everything create-desktop.sh made, the agent's account and its files included. Runs as root.
# The shared folder stays, because the person's own files may be in it.
#
# usage: remove-desktop.sh <account>
set -eu
account=$1
here=$(cd "$(dirname "$0")" && pwd)
id=io.github.fredick-nc.skydive-window

if user=$(id -u "$account" 2>/dev/null); then
  launchctl bootout "gui/$user" 2>/dev/null || true
  # macOS keeps this by number, and the next account may get the same one.
  while read -r service; do launchctl enable "user/$user/$service" || true; done <"$here/not-needed.txt"
  dseditgroup -o edit -d "$account" -t user com.apple.access_screensharing 2>/dev/null || true
  sysadminctl -deleteUser "$account" 2>&1
fi

launchctl bootout "system/$id.firewall" 2>/dev/null || true
pfctl -a com.apple/skydive-window -F all 2>/dev/null || true
rm -rf "/Library/LaunchDaemons/$id.firewall.plist" "/Library/Application Support/Skydive Window"

! id "$account" >/dev/null 2>&1 # sysadminctl reports success even when it fails
