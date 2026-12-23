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
who; try first 45; who; stack iconservicesagent; stack iconservicesd
try "again" 45
killall iconservicesagent; try "after the agent was started anew" 45; who
sudo killall iconservicesd iconservicesagent; try "after both were started anew" 60; who
try last 120; who
log show --last 8m --style compact --predicate 'process CONTAINS "iconservices"' 2>/dev/null | tail -40 | cut -c1-220
true
