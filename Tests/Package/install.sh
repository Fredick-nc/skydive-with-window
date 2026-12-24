#!/bin/bash
# What someone gets who installs the package: a command that installs, opens, updates and removes the app.
#
# usage: install.sh    (after "make npm")
set -euo pipefail
[ "${GITHUB_ACTIONS:-}" = true ] || { echo "This removes the app and grants permissions behind macOS's back. For CI only."; exit 1; }
cd "$(dirname "$0")/../.."

app="/Applications/Skydive Window.app"
id=io.github.fredick-nc.skydive-window
program="$app/Contents/MacOS/SkydiveWindow"
failures=0
check() { # check <what> <actual> <expected>
  if [ "$2" = "$3" ]; then echo "ok      $1"; else echo "FAILED  $1: [$2] instead of [$3]"; failures=$((failures + 1)); fi
}
running() { for _ in $(seq 40); do pgrep -x SkydiveWindow && return; sleep 0.5; done; }

npm install -g ./build/skydive-window.tgz # without "./" npm takes it for a repository on GitHub
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
check "it knows its version" "$(skydive-window --version)" "$version"

check "and that nothing is set up" "$(skydive-window status | tail -1)" "Desktop: not set up yet"

skydive-window
first="$(running)"
check "it installs and opens the app" "$([ -n "$first" ] && echo yes)" yes
check "for both kinds of Mac" "$(lipo -archs "$program" | xargs -n1 | sort | xargs)" "arm64 x86_64"
check "with its signature intact" "$(codesign --verify --strict "$app" 2>&1)" ""
check "and nothing for macOS to warn about" "$(xattr -r "$app" | grep -c quarantine || true)" 0
plutil -lint "$app/Contents/Info.plist" "$app"/Contents/Resources/*.plist "$app"/Contents/Resources/zh-Hans.lproj/*.strings
for script in create-desktop remove-desktop; do sh -n "$app/Contents/Resources/$script.sh"; done

skydive-window
check "the second time it only opens it" "$(running)" "$first"

permissions="/Library/Application Support/com.apple.TCC/TCC.db"
allowed() { sudo sqlite3 "$permissions" "select count(*) from access where service = 'kTCCServiceAccessibility' and client = '$id' and auth_value = 2"; }
sudo sqlite3 "$permissions" "insert or replace into access
  (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags)
  values ('kTCCServiceAccessibility', '$id', 0, 2, 4, 1, 'UNUSED', 0)"
check "the person allows it to use Accessibility" "$(allowed)" 1
echo "an older version" >>"$program"
skydive-window
check "another version is replaced" "$(codesign --verify --strict "$app" 2>&1)" ""
check "and started anew" "$([ "$(running)" != "$first" ] && echo yes)" yes
check "with no permission left over from the old one" "$(allowed)" 0

skydive-window quit
check "it quits" "$(pgrep -x SkydiveWindow || echo closed)" closed
skydive-window uninstall
check "and leaves" "$(ls -d "$app" 2>/dev/null || echo gone)" gone

[ $failures = 0 ] || exit 1
