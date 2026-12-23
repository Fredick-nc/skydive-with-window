#!/bin/bash
# Sets the app up on a CI Mac the way its setup window does, without anyone there to answer macOS's questions.
#
# usage: prepare.sh    (needs the installed app)
set -euo pipefail
[ "${GITHUB_ACTIONS:-}" = true ] || { echo "This grants permissions behind macOS's back. For CI only."; exit 1; }

id=io.github.fredick-nc.skydive-window
account=skydive-window
app="/Applications/Skydive Window.app"
password="ci-$RANDOM$RANDOM"

# Step 2 of the setup window, with sudo in place of macOS's password prompt
sudo /bin/sh "$app/Contents/Resources/create-desktop.sh" "$account" "$password" "$(id -u)"
security add-generic-password -a "$account" -s "$id" -w "$password" -A
defaults write "$id" knowsFirstSteps -bool true

# Steps 3 and 4: what the switches in System Settings do
allow() { # allow <service> <bundle id or path> <0 for a bundle id, 1 for a path>
  sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access
    (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags)
    values ('kTCCService$1', '$2', $3, 2, 4, 1, 'UNUSED', 0)"
}
allow Accessibility "$id" 0
allow ScreenCapture com.apple.screensharing.agent 0
allow PostEvent com.apple.screensharing.agent 0
allow Accessibility "/Users/Shared/Skydive Shared/hands" 1 # the stand-in for the agent, see run.sh
sudo launchctl enable system/com.apple.screensharing
sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist

# GitHub's image starts helpers of its virtual machines in every login session. In a second one they break the runner.
for agent in /Library/LaunchAgents/*.plist; do
  sudo launchctl disable "user/$(id -u "$account")/$(plutil -extract Label raw "$agent")"
done
