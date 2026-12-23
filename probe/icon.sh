#!/bin/bash
# Temporary: how long GitHub's Macs take for the first icon, and what helps.
set -uo pipefail
swiftc -o /tmp/hands Tests/EndToEnd/hands.swift 2>/dev/null
try() { # try <name> <limit>
  local start=$SECONDS; /tmp/hands icon & local p=$!
  while kill -0 $p 2>/dev/null && [ $((SECONDS - start)) -lt $2 ]; do sleep 1; done
  if kill -0 $p 2>/dev/null; then echo "$1: nothing after $((SECONDS - start)) s"; kill $p; else echo "$1: there after $((SECONDS - start)) s"; fi
}
who() { ps -axo pid,user,state,etime,time,comm | grep -i iconservices | grep -v grep; uptime; }
stack() { sudo sample "$1" 1 -file /tmp/s.txt >/dev/null 2>&1; echo "== $1"; sed -n '/Call graph/,/Total number/p' /tmp/s.txt | sed -E 's/^[ +!:|]*//' | cut -c1-150 | head -70; }
me=gui/$(id -u)
launchctl print $me | grep -i iconserv; label=$(launchctl print $me | grep -io 'com.apple.iconservices.iconservicesagent' | head -1); echo "label [$label]"
state() { launchctl print $me/$label 2>&1 | grep -E 'state|pid|runs|spawn|exit|pended|jetsam|type|throttle|efficien|error' | tr -s '\t\n' ' '; echo; }
who; state; /tmp/hands icon & p=$!; sleep 15; state; kill -0 $p && echo "still waiting"
echo "kickstart:"; launchctl kickstart -p $me/$label; sleep 3; kill -0 $p 2>/dev/null && echo "still waiting" || echo "answered"; state
try "after the kick" 60; state; sleep 90; state
echo "kickstart:"; launchctl kickstart -p $me/$label; try "after 90 s and a kick" 60; state
sleep 90; try "after 90 s without" 60
sudo log show --last 9m --style compact --predicate 'process == "launchd" AND eventMessage CONTAINS "iconservicesagent"' 2>/dev/null | tail -40 | cut -c1-240
true
