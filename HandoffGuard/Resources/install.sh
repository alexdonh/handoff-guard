#!/bin/bash
# Installs the LaunchAgent for every user and starts it in every session already logged in,
# so nobody has to log out. Run as root by Handoff Guard's first-run setup; safe to run again.
set -eu
LABEL=io.github.alexdonh.handoffguard
PLIST=/Library/LaunchAgents/$LABEL.plist
install -m 644 -o root -g wheel "$(dirname "$0")/$LABEL.plist" "$PLIST"
for uid in $(ps -axo uid=,comm= | awk '$2 ~ /loginwindow$/ && $1 != 0 {print $1}' | sort -u); do
  launchctl bootout gui/"$uid"/$LABEL 2>/dev/null || true
  launchctl bootstrap gui/"$uid" "$PLIST" || echo "warning: couldn't start for uid $uid" >&2
done
