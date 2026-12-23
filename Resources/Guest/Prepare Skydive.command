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

echo
echo "Which agent will work here? / 让谁在这里工作?"
echo "  1  Skydive (ChatGPT)"
echo "  2  Freefall (open source / 开源)"
read "agent?1 / 2: "
if [[ "$agent" == 2 ]]; then
  curl -fsSL https://walidboulanouar.github.io/freefall/install.sh | sh
  echo "In Freefall choose Drive mode and share the whole screen: the pointer here is its own."
  echo "在 Freefall 里选择 Drive 模式并共享整个屏幕:这里的指针归它自己用。"
elif (( ${$(sw_vers -productVersion)%%.*} < 26 )); then
  open "x-apple.systempreferences:com.apple.Software-Update-Settings.extension"
  echo "Skydive needs macOS 26 or later. Update this desktop, then run this again."
  echo "Skydive 需要 macOS 26 或更高。请先更新这个桌面的系统,再运行一次。"
else
  open "https://chatgpt.com/download/"
  echo "Install ChatGPT from the page that just opened, then open Skydive."
  echo "从刚打开的网页安装 ChatGPT,然后打开 Skydive。"
fi
