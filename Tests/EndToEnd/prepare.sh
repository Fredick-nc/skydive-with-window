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

# The app puts the password into the keychain itself. Here it finds it there, in a keychain that lets it.
keychain=ci.keychain
security create-keychain -p ci "$keychain"
security default-keychain -s "$keychain"
security unlock-keychain -p ci "$keychain"
security set-keychain-settings "$keychain" # never lock it again
security add-generic-password -a "$account" -s "$id" -w "$password" -A "$keychain"
signature="$(codesign -dvvv "$app" 2>&1 | sed -n 's/^CDHash=//p')"
security set-generic-password-partition-list -a "$account" -s "$id" -S "apple-tool:,apple:,cdhash:$signature" -k ci "$keychain" >/dev/null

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

# And what an agent is allowed when it is set up: the test's own one and Freefall
for agent in hands freefall/app/build/freefall-client; do
  allow Accessibility "/Users/Shared/Skydive Shared/$agent" 1
  allow ScreenCapture "/Users/Shared/Skydive Shared/$agent" 1
done

sudo launchctl enable system/com.apple.screensharing
sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist

# GitHub's image starts helpers of its virtual machines in every login session. In a second one they break the runner.
for agent in /Library/LaunchAgents/*.plist; do
  sudo launchctl disable "user/$(id -u "$account")/$(plutil -extract Label raw "$agent")"
done

# Metal in macOS 26 refuses the graphics of GitHub's virtual Macs, so the program that draws icons crashes at every
# start, and everything that needs an icon hangs, dialogs for example. Without it macOS shows plain icons at once.
if [[ "$(sw_vers -productVersion)" == 26.* ]]; then
  icons=com.apple.iconservices.iconservicesagent
  launchctl bootout "gui/$(id -u)/$icons"
  sudo launchctl disable "user/$(id -u "$account")/$icons"
fi
