#!/bin/bash
# Temporary: records the app at work, for the README. Prints the pictures and the film into the log.
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd; T=/tmp/shots; mkdir -p $T
show() { sips -s format jpeg -s formatOptions ${3:-85} -Z ${4:-1920} "$1" --out "$T/$2.jpg" >/dev/null 2>&1; echo "IMG $2 $(base64 -i "$T/$2.jpg" | tr -d '\n')"; }
swiftc -O -o /tmp/stage probe/stage.swift || exit 1
defaults write -g AppleLanguages -array zh-Hans en; defaults write -g AppleLocale zh_CN
APP="/Applications/Skydive Window.app"
/tmp/stage wallpaper "$1"; osascript -e 'tell application "Dock" to quit' >/dev/null 2>&1; sleep 1
# the setup window, before anything is set up
open "$APP"; sleep 5; screencapture -x -o -l "$(/tmp/stage window)" $T/setup.png; show $T/setup.png setup 90; osascript -e 'quit app "Skydive Window"'; sleep 1
$here/prepare.sh >/dev/null 2>&1; source $here/helpers.sh
sudo -H -u skydive-window defaults write -g AppleLanguages -array zh-Hans en; sudo -H -u skydive-window defaults write -g AppleLocale zh_CN
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access(service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) values('kTCCServiceAccessibility','/Users/Shared/Skydive Shared/stage',1,2,4,1,'UNUSED',0)"
cp /tmp/stage "$shared/stage"
open "$APP"; await_desktop; sleep 25
as_agent "$shared/stage" wallpaper "$2"; as_agent_in_background plan "$shared/stage" editor plan; sleep 3
osascript -e 'tell application "Finder" to close windows' >/dev/null 2>&1
/tmp/stage cursor 2; as_agent "$shared/stage" cursor 2.6
/tmp/stage place 760 60 1130 0 & sleep 1
/tmp/stage editor mine & sleep 3
screencapture -x $T/both.png; show $T/both.png both 90
film() { screencapture -v -C -V $2 $T/$1.mov & film=$!; sleep 2.5; }
send() { base64 -i $T/$1.mov | fold -w 60000 | sed "s/^/MOV $1 /"; }
film side 22; as_agent_in_background act "$shared/stage" act plan; /tmp/stage act mine; wait $film
(sleep 6.2; screencapture -x $T/control.png) & film control 17; /tmp/stage act control; wait $film
show $T/control.png control 90; send side; send control
true
