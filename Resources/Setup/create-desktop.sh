#!/bin/sh
# Creates the agent's desktop: an account of its own on this Mac. Runs as root, after macOS has asked for an
# administrator's password. Running it again repairs whatever is missing.
#
# usage: create-desktop.sh <account> <its password> <user id of the person whose Mac this is>
set -eu
account=$1 password=$2 owner=$3
here=$(cd "$(dirname "$0")" && pwd)
id=io.github.fredick-nc.skydive-window
support="/Library/Application Support/Skydive Window"
shared="/Users/Shared/Skydive Shared"
home="/Users/$account"

# --- The account: an ordinary one, without administrator rights

if id "$account" >/dev/null 2>&1; then
  dscl . -passwd "/Users/$account" "$password"
else
  # The password is visible to other programs on this Mac for the moment this takes. Nothing else accepts it.
  sysadminctl -addUser "$account" -fullName "Skydive" -home "$home" -password "$password" 2>&1
  id "$account" >/dev/null # sysadminctl reports success even when it fails
fi
[ -d "$home/Library" ] || createhomedir -c -u "$account" >/dev/null
as_agent() { (cd / && sudo -H -u "$account" "$@"); }

# No questions at the first login, no screen saver and no lock: nobody is there to unlock it.
as_agent touch "$home/.skipbuddy"
as_agent defaults -currentHost write com.apple.screensaver idleTime -int 0
as_agent sysadminctl -screenLock off -password "$password" >/dev/null 2>&1 || true

# --- Less work for this Mac: no widgets, no Siri and its suggestions, no search through photos, which are for people

while read -r service; do launchctl disable "user/$(id -u "$account")/$service" || true; done <"$here/not-needed.txt"

# --- The relay, which starts with the agent's login session

install -d -m 755 "$support"
install -d -m 755 -o "$account" "$support/relay"
as_agent mkdir -p "$home/Library/LaunchAgents"
relay="$home/Library/LaunchAgents/$id.relay.plist"
cp "$here/$id.relay.plist" "$relay"
plutil -insert ProgramArguments -string "$owner" -append "$relay"
chown "$account" "$relay"

# --- The shared folder, where files of either account belong to both

mkdir -p "$shared"
chown "$owner" "$shared"
rights="list,search,add_file,add_subdirectory,delete_child,read,write,execute,append,delete,file_inherit,directory_inherit"
for user in "$owner" "$account"; do
  chmod +a "user:$(id -un "$user") allow $rights" "$shared"
done
as_agent ln -sfn "$shared" "$home/Desktop/Skydive Shared"

# --- Screen Sharing: the account may use it, and only from this Mac

group=com.apple.access_screensharing
if ! dseditgroup -o read "$group" >/dev/null 2>&1; then
  # As long as there is no such group everyone may. Administrators still can afterwards.
  dseditgroup -o create -r "Screen Sharing Service" "$group"
  dseditgroup -o edit -a admin -t group "$group"
fi
dseditgroup -o edit -a "$account" -t user "$group"

# Whoever had Screen Sharing on before uses it from other computers, which goes on working.
firewall="/Library/LaunchDaemons/$id.firewall.plist"
if [ -f "$firewall" ] || ! nc -z 127.0.0.1 5900 2>/dev/null; then
  cp "$here/this-mac-only.pf" "$support/"
  cp "$here/$id.firewall.plist" "$firewall"
  chown root:wheel "$firewall" "$support/this-mac-only.pf"
  chmod 644 "$firewall" "$support/this-mac-only.pf"
  launchctl bootout "system/$id.firewall" 2>/dev/null || true
  launchctl bootstrap system "$firewall"
fi
