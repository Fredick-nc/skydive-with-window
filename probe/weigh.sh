#!/bin/bash
# Temporary: what the second desktop costs, and what is saved without background services nobody needs there.
# usage: weigh.sh as-is|lean
set -uo pipefail
cd "$(dirname "$0")/.."; here=Tests/EndToEnd
$here/prepare.sh >/dev/null 2>&1; source $here/helpers.sh
swap() { sysctl -n vm.swapusage; vm_stat | awk '/Pages (active|wired|occupied)/{gsub("\\.","",$NF); s+=$NF} END{printf "used %d MB\n", s*4096/1048576}'; }
if [ "$1" = lean ]; then
  for name in $(cat probe/lean.txt); do sudo launchctl disable "user/$agent_id/$name" || echo "cannot disable $name"; done
fi
echo "### before"; swap
open "/Applications/Skydive Window.app"; await_desktop
weigh() {
  echo "### $1"; swap
  sudo top -l 1 -n 900 -stats pid,uid,mem,time,command > /tmp/top
  awk -v id="$agent_id" '$2==id {m=$3; gsub(/[+-]/,"",m); u=substr(m,length(m)); v=m+0; if(u=="K")v/=1024; if(u=="G")v*=1024; if(u=="B")v/=1048576; s+=v; n++; split($4,t,":"); c+=t[1]*60+t[2]} END{printf "agent: %d processes, %d MB, %d s of processor time\n", n, s, c}' /tmp/top
}
sleep 60; weigh "after 1 minute"; sleep 100; weigh "after 3 minutes"
sudo launchctl print "gui/$agent_id" | awk '$1>0 && NF==3 {print $1, $3}' > /tmp/labels; sudo launchctl print "user/$agent_id" | awk '$1>0 && NF==3 {print $1, $3}' >> /tmp/labels
echo "### the heaviest"; awk -v id="$agent_id" 'NR==FNR{l[$1]=$2; next} $2==id {m=$3; gsub(/[+-]/,"",m); u=substr(m,length(m)); v=m+0; if(u=="K")v/=1024; if(u=="G")v*=1024; if(u=="B")v/=1048576; c=$5; for(i=6;i<=NF;i++)c=c" "$i; printf "%7.1f MB %9s  %-34s %s\n", v, $4, c, l[$1]}' /tmp/labels /tmp/top | sort -rn | head -90
echo "### WindowServer"; grep -i windowserver /tmp/top
me picture click 300 300 2; agent move 300 310; echo "still works: $(agent where)"
true
