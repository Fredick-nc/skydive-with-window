#!/bin/bash
# Temporary: account, screen sharing and tools for daemon.sh
cd "$(dirname "$0")"; PW=probe-1234; sw_vers -productVersion; uname -m
sudo sysadminctl -addUser skydive -fullName Skydive -password $PW 2>&1 | tail -1; sudo createhomedir -c -u skydive >/dev/null 2>&1; sudo -u skydive touch /Users/skydive/.skipbuddy
swiftc -O pointer.swift -o /tmp/pointer && chmod 755 /tmp/pointer; python3 -m venv /tmp/venv && /tmp/venv/bin/pip install -q cryptography
sudo dseditgroup -o create -q com.apple.access_screensharing; sudo dseditgroup -o edit -a skydive -t user com.apple.access_screensharing
for x in kTCCServicePostEvent kTCCServiceScreenCapture kTCCServiceAccessibility; do sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or replace into access(service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) values('$x','com.apple.screensharing.agent',0,2,4,1,'UNUSED',0)"; done
sudo launchctl enable system/com.apple.screensharing; sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist
mkdir -p /tmp/node && (cd /tmp/node && npm init -y >/dev/null && npm i --silent @actions/artifact@2 2>&1 | tail -2)
cat > /tmp/node/send.js <<'J'
const { DefaultArtifactClient } = require('@actions/artifact'); const fs = require('fs')
new DefaultArtifactClient().uploadArtifact(process.env.ARTIFACT, fs.readdirSync('/tmp/out').map(f => '/tmp/out/' + f), '/tmp/out', { retentionDays: 1 }).then(r => console.log(r), e => { console.log(e); process.exit(1) })
J
cp -R . /tmp/probe; { echo "export NAME=$1 PY=/tmp/venv/bin/python3 NODE_DIR=/tmp/node"; env | grep -E '^(ACTIONS_R|GITHUB_|RUNNER_)' | sed -E "s/^([^=]+)=(.*)$/export \1='\2'/"; } > /tmp/probe.env; chmod 600 /tmp/probe.env
sudo tee /Library/LaunchDaemons/local.probe.plist >/dev/null <<'P'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>Label</key><string>local.probe</string><key>ProgramArguments</key><array><string>/bin/bash</string><string>/tmp/probe/daemon.sh</string></array><key>RunAtLoad</key><true/><key>StandardErrorPath</key><string>/tmp/daemon.log</string><key>StandardOutPath</key><string>/tmp/daemon.log</string></dict></plist>
P
sudo launchctl bootstrap system /Library/LaunchDaemons/local.probe.plist; echo "started $?"
for i in $(seq 1 20); do sleep 6; sudo test -e /tmp/out/state-6.txt && break; done; sleep 12; cat /tmp/send.log /tmp/daemon.log; sudo cat /tmp/out/client.txt /tmp/out/both-*.txt
true
