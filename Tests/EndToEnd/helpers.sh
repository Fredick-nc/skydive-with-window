# What the tests share: checks, two pairs of hands, and commands on the agent's desktop. To be sourced.

agent_id="$(id -u skydive-window)"
shared="/Users/Shared/Skydive Shared"
hands="$shared/hands"
[ -x "$hands" ] || swiftc -O -o "$hands" "$(dirname "${BASH_SOURCE[0]}")/hands.swift"

me() { "$hands" "$@"; sleep 0.3; }
agent() { as_agent "$hands" "$@"; }
npm_command() { node "$(dirname "${BASH_SOURCE[0]}")/../../npm/bin/skydive-window.js" "$@"; }

failures=0
check() { # check <what> <actual> <expected>
  if [ "$2" = "$3" ]; then echo "ok      $1"; else echo "FAILED  $1: [$2] instead of [$3]"; failures=$((failures + 1)); diagnose; fi
}

# --- Commands on the agent's desktop, as programs of its login session

as_agent_in_background() { # as_agent_in_background <name> <command...>    output in $shared/<name>.log
  local name=$1 plist
  shift
  plist="$(mktemp -d)/local.$name.plist"
  plutil -create xml1 "$plist"
  plutil -insert Label -string "local.$name" "$plist"
  plutil -insert RunAtLoad -bool true "$plist"
  plutil -insert ProcessType -string Interactive "$plist"
  plutil -insert StandardOutPath -string "$shared/$name.log" "$plist"
  plutil -insert StandardErrorPath -string "$shared/$name.log" "$plist"
  plutil -insert ProgramArguments -array "$plist"
  for argument; do plutil -insert ProgramArguments -string "$argument" -append "$plist"; done
  sudo chown root:wheel "$plist"
  sudo truncate -c -s 0 "$shared/$name.log" 2>/dev/null || true
  sudo launchctl bootstrap "gui/$agent_id" "$plist"
}

as_agent() { # as_agent <command...>    waits until it is done and prints its output
  as_agent_in_background once "$@"
  # Not "until it no longer runs": on a busy Mac it takes a moment to start.
  for _ in $(seq 600); do
    [[ "$(sudo launchctl print "gui/$agent_id/local.once")" == *"(never exited)"* ]] || break
    sleep 0.1
  done
  sleep 0.2
  sudo launchctl bootout "gui/$agent_id/local.once"
  cat "$shared/once.log" 2>/dev/null || true
}

state_of() { # state_of <name>    T: stopped, S: waiting for something to do
  local process
  process="$(sudo launchctl print "gui/$agent_id/local.$1" | awk '/^\tpid = /{print $3}')"
  ps -o state= -p "$process" | cut -c1
}

await_desktop() { # until the desktop is there and the app has let its programs go
  local relay="gui/$agent_id/io.github.fredick-nc.skydive-window.relay" start=$SECONDS
  until sudo launchctl print "$relay" 2>/dev/null | grep -q "state = running" && pgrep -u "$agent_id" -x Dock >/dev/null &&
    lsof -a -p "$(pgrep -u "$(id -u)" -x SkydiveWindow)" -U 2>/dev/null | grep -q -- '->'; do
    [ $((SECONDS - start)) -lt 300 ] || { echo "FAILED  no desktop after $((SECONDS - start)) s"; diagnose; exit 1; }
    sleep 1
  done
  sleep 2
  echo "        (the desktop is there after $((SECONDS - start)) s)"
}

diagnose() { # what is there, for the log of a failed run
  echo "--- the app and its connections"
  pgrep -lf SkydiveWindow || true
  lsof -a -p "$(pgrep -u "$(id -u)" -x SkydiveWindow)" -i 2>/dev/null || true
  echo "--- what the app is waiting for"
  sample "$(pgrep -u "$(id -u)" -x SkydiveWindow)" 1 -file /dev/stdout 2>/dev/null | sed -n '/com.apple.main-thread/,/ Thread_/p' | sed -E 's/^[ +!:|]*//' | tail -25 | cut -c1-140 || true
  echo "--- the relay"
  sudo launchctl print "gui/$agent_id/io.github.fredick-nc.skydive-window.relay" 2>&1 | grep -E 'state|pid|exit|runs|path|not find' || true
  sudo ls -la "/Library/Application Support/Skydive Window/relay" "/Users/skydive-window/Library/LaunchAgents" || true
  echo "--- the agent's programs"
  ps -o pid,state,etime,comm -u "$agent_id" | tail -15 || true
}
