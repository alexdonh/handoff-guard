#!/bin/bash
# Remove HandoffGuard. Every user's Handoff setting is restored before anything is removed.
#
#   sudo bash /Applications/HandoffGuard.app/Contents/Resources/uninstall.sh
set -u
if [ "$(id -u)" -ne 0 ]; then
  echo "error: run with sudo" >&2
  exit 1
fi
APP=/Applications/HandoffGuard.app/Contents/MacOS/HandoffGuard
LABEL=io.github.alexdonh.handoffguard

if [ -x "$APP" ]; then
  # 1. Logged-in users: restore inside their own GUI session, then stop the agent.
  for uid in $(ps -axo uid=,comm= | awk '$2 ~ /loginwindow$/ && $1 != 0 {print $1}' | sort -u); do
    echo "==> restore uid $uid"
    launchctl asuser "$uid" sudo -u "#$uid" "$APP" --restore-and-exit >/dev/null
    launchctl bootout gui/"$uid"/$LABEL 2>/dev/null
  done
  # 2. Users not logged in but possibly left yielded (for example after a reboot).
  for home in /Users/*; do
    [ -f "$home/Library/Preferences/$LABEL.plist" ] || continue
    user=$(basename "$home")
    echo "==> restore $user"
    sudo -u "$user" -H "$APP" --restore-and-exit >/dev/null
  done
fi

# 3. Remove files.
rm -f /Library/LaunchAgents/$LABEL.plist
rm -rf /Applications/HandoffGuard.app
pkgutil --forget io.github.alexdonh.handoffguard.pkg >/dev/null 2>&1
echo "HandoffGuard removed."
