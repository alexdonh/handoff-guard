#!/bin/bash
# Removes Handoff Guard. Every user's Handoff setting is put back before anything is removed.
# Run as root by the menu's Uninstall item, or by hand:
#
#   sudo bash "/Applications/Handoff Guard.app/Contents/Resources/uninstall.sh"
set -u
if [ "$(id -u)" -ne 0 ]; then
  echo "error: run with sudo" >&2
  exit 1
fi
APP="/Applications/Handoff Guard.app/Contents/MacOS/HandoffGuard"
LABEL=io.github.alexdonh.handoffguard
GUI_UIDS=$(ps -axo uid=,comm= | awk '$2 ~ /loginwindow$/ && $1 != 0 {print $1}' | sort -u)

if [ -x "$APP" ]; then
  # 1. Logged-in users: restore inside their own GUI session. Paused, so a running agent leaves it alone.
  for uid in $GUI_UIDS; do
    echo "==> restore uid $uid"
    launchctl asuser "$uid" sudo -u "#$uid" "$APP" --restore-and-exit >/dev/null
  done
  # 2. Users not logged in but possibly left yielded (for example after a reboot).
  for home in /Users/*; do
    [ -f "$home/Library/Preferences/$LABEL.plist" ] || continue
    user=$(basename "$home")
    echo "==> restore $user"
    sudo -u "$user" -H "$APP" --restore-and-exit >/dev/null
  done
fi

# 3. Remove files, then stop the agents. Last, because stopping may end the app that started this.
rm -f /Library/LaunchAgents/$LABEL.plist
rm -rf "/Applications/Handoff Guard.app"
for uid in $GUI_UIDS; do
  launchctl bootout gui/"$uid"/$LABEL 2>/dev/null
  launchctl asuser "$uid" sudo -u "#$uid" defaults delete $LABEL 2>/dev/null
done
for home in /Users/*; do
  [ -f "$home/Library/Preferences/$LABEL.plist" ] || continue
  sudo -u "$(basename "$home")" -H defaults delete $LABEL 2>/dev/null
done
echo "Handoff Guard removed."
