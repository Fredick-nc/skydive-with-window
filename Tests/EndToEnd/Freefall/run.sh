#!/bin/bash
# Runs Freefall the way it works on the agent's desktop: on a virtual Mac of its own, in Drive mode, which
# posts to the system pointer. It proves the two facts this project is built on, with a real agent:
#   - Drive needs a pointer to itself: it moves the one of the desktop it runs on.
#   - Anyone else moving that pointer stops it, so the window must not pass your pointer on while you watch.
#
# Needs Python 3.11+, Swift, and Accessibility and Screen Recording for the shell. Takes over the pointer.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
cd "$work"

[ "$(sysctl -n kern.hv_vmm_present)" = 1 ] || { echo "Run this on a virtual Mac, not on your own."; exit 1; }

git clone -q --depth 1 --branch v0.3.0 https://github.com/walidboulanouar/freefall
python3 -m venv python
python/bin/pip install -q ./freefall &
FREEFALL_CONFIG=debug freefall/app/scripts/bundle.sh >build.log 2>&1 || { tail -30 build.log; exit 1; }
wait $!
swiftc -o mouse "$here/mouse.swift"

client=freefall/app/build/freefall-client
trap 'kill $(jobs -p) 2>/dev/null; pkill -x FixtureApp' EXIT
await() { # await <text> <file>
  for _ in $(seq 60); do grep -q "$1" "$2" && return; sleep 0.5; done
  echo "FAILED  no \"$1\" in $2"; tail -40 ./*.log; exit 1
}
# The commands below name every step themselves, so the model is never asked and does not have to exist.
# Clients other than Freefall.app have to be allowed to use Drive.
echo 'drive_allowed = true' >drive.toml
python/bin/freefall serve --config drive.toml --port 8765 --provider ollama:none --decider local >brain.log 2>&1 &
open -n freefall/app/build/FixtureApp.app
await listening brain.log
# The whole screen: limited to one app, Drive takes the Dock's invisible full-screen window for an obstacle.
$client connect --brain ws://127.0.0.1:8765 --mode drive --drive-consent --capture screen --confirm yes >client.log 2>&1 &
await 'frame seq' client.log

field="$($client locate --app FixtureApp --id search-field)"
button="$($client locate --app FixtureApp --id search-button)"
act() { python3 freefall/app/scripts/brain_ctl.py act "$@" >>act.log 2>&1 || true; }
read_field() { $client read --app FixtureApp --id "$1"; }

failures=0
check() { # check <what> <actual> <expected>
  if [ "$2" = "$3" ]; then echo "ok      $1"; else echo "FAILED  $1: [$2] instead of [$3]"; failures=$((failures + 1)); fi
}

before="$(./mouse where)"
act "click $field" 'type "Jev"' "click $button"
check "Drive works on a virtual Mac" "$(read_field result-label)" "Results for Jev"
check "Drive moves the pointer of its desktop" "$([ "$(./mouse where)" != "$before" ] && echo moved)" moved

act "click $field" 'wait 2000' 'type " one"'
check "left alone, it finishes" "$(read_field search-field)" "Jev one"

(sleep 1 && ./mouse nudge) &
act "click $field" 'wait 2000' 'type " two"'
check "a pointer moved by someone else stops it" "$(read_field search-field)" "Jev one"
check "and it says why" "$(grep -c 'nack user-input' client.log)" 1

if [ $failures != 0 ]; then tail -40 client.log brain.log act.log; exit 1; fi
