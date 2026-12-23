#!/bin/bash
# The same with a real agent on the desktop: Freefall, whose Drive mode posts to the system pointer the way
# Skydive does, marks its events, and stops as soon as someone else moves that pointer.
#
# usage: freefall.sh    (after separation.sh, while the app is open. Needs Python 3.11 or later)
set -euo pipefail
source "$(dirname "$0")/helpers.sh"

freefall="$shared/freefall"
git clone -q --depth 1 --branch v0.3.0 https://github.com/walidboulanouar/freefall "$freefall"
python3 -m venv "$freefall/python"
# The pinned version has to be compiled on an Intel Mac, which takes longer than everything else together.
sed -i '' 's/"cryptography==[^"]*"/"cryptography"/' "$freefall/pyproject.toml"
"$freefall/python/bin/pip" install -q --only-binary cryptography "$freefall" &
FREEFALL_CONFIG=debug "$freefall/app/scripts/bundle.sh" >"$freefall/build.log" 2>&1 || { tail -30 "$freefall/build.log"; exit 1; }
wait $!

client="$freefall/app/build/freefall-client"
await() { # await <text> <name>
  for _ in $(seq 60); do grep -q "$1" "$shared/$2.log" && return; sleep 0.5; done
  echo "FAILED  no \"$1\" from $2"; tail -40 "$shared"/*.log; exit 1
}
# The commands below name every step themselves, so the model is never asked and does not have to exist.
# Clients other than Freefall.app have to be allowed to use Drive.
echo 'drive_allowed = true' >"$freefall/drive.toml"
as_agent_in_background brain "$freefall/python/bin/freefall" serve --config "$freefall/drive.toml" --port 8765 --provider ollama:none --decider local
as_agent open -n "$freefall/app/build/FixtureApp.app"
await listening brain
# The whole screen: limited to one app, Drive takes the Dock's invisible full-screen window for an obstacle.
as_agent_in_background client "$client" connect --brain ws://127.0.0.1:8765 --mode drive --drive-consent --capture screen --confirm yes
await 'frame seq' client

field="$(as_agent "$client" locate --app FixtureApp --id search-field)"
button="$(as_agent "$client" locate --app FixtureApp --id search-button)"
act() { as_agent "$freefall/python/bin/python3" "$freefall/app/scripts/brain_ctl.py" act "$@" >>"$freefall/act.log" 2>&1; }
read_field() { as_agent "$client" read --app FixtureApp --id "$1"; }

echo "--- Freefall in Drive mode"
me move 111 112
before="$(agent where)"
act "click $field" 'type "Jev"' "click $button"
check "it works on its own desktop" "$(read_field result-label)" "Results for Jev"
check "with the pointer of that desktop" "$([ "$(agent where)" != "$before" ] && echo moved)" moved
check "and not with yours" "$(me where)" "111 112"

(for step in $(seq 60); do "$hands" move $((300 + step * 5)) 900; sleep 0.05; done) &
act "click $field" 'wait 2000' 'type " one"'
wait $!
check "your mouse does not stop it" "$(read_field search-field)" "Jev one"

open "/Applications/Skydive Window.app"; sleep 1
me picture click 1200 300 2 # takes control
(sleep 1; me picture move 900 500; me picture move 950 520) &
act "click $field" 'wait 2000' 'type " two"'
wait $!
check "taking control does" "$(read_field search-field)" "Jev one"
open -a Finder

if [ $failures != 0 ]; then tail -40 "$shared"/{client,brain}.log "$freefall/act.log"; exit 1; fi
