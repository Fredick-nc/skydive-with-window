#!/bin/zsh
# Run this once INSIDE Skydive's desktop (Finder > My Shared Files > Prepare Skydive).
# 在 Skydive 的桌面【里面】运行一次(访达 > My Shared Files > Prepare Skydive)。
#
# An agent cannot work on a desktop that sleeps or locks itself, so this turns both off here.
# Your own Mac is not touched.
set -eu

if [[ "$(sysctl -n kern.hv_vmm_present)" != 1 ]]; then
  echo "This is your own Mac, not Skydive's desktop. Nothing was changed."
  echo "这是你自己的 Mac,不是 Skydive 的桌面。没有做任何修改。"
  exit 1
fi

echo "Keeping this desktop awake / 关闭睡眠 (asks for this desktop's password / 需要这个桌面的登录密码)"
sudo pmset -a sleep 0 displaysleep 0 disksleep 0
defaults -currentHost write com.apple.screensaver idleTime -int 0

echo "Never locking the screen / 关闭自动锁屏 (asks for the password again / 再输入一次密码)"
sysadminctl -screenLock off -password -

echo "Opening the ChatGPT download page / 打开 ChatGPT 下载页"
open "https://chatgpt.com/download/"

echo "Done / 完成"
