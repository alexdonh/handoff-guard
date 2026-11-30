#!/bin/zsh
# Health check for TESTING.md: --status for every logged-in user, then CPU, idle wakeups and memory
# of each running agent.
#
#   sudo scripts/check.sh
set -uo pipefail
if [[ $EUID -ne 0 ]]; then echo "error: run with sudo" >&2; exit 1; fi
APP="/Applications/Handoff Guard.app/Contents/MacOS/HandoffGuard"

for uid in $(ps -axo uid=,comm= | awk '$2 ~ /loginwindow$/ && $1 != 0 {print $1}' | sort -u); do
  echo "==> $(id -un "$uid") (uid $uid)"
  launchctl asuser "$uid" sudo -u "#$uid" "$APP" --status
done

for pid in $(pgrep -x HandoffGuard); do
  echo "==> pid $pid ($(ps -o user= -p "$pid"))"
  top -l 2 -pid "$pid" -stats pid,cpu,idlew,mem | tail -1
  footprint "$pid" 2>/dev/null | grep -i 'phys_footprint:'
  ls -lh "$APP" | awk '{print "binary", $5}'
done
