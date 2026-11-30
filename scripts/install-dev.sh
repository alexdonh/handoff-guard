#!/bin/zsh
# Build a Release copy (ad-hoc signed) into /Applications. First time: opens it, which runs the
# all-users setup. Already set up: restarts the agent in every logged-in session (admin password).
# Undo: menu › Uninstall HandoffGuard…, or sudo bash HandoffGuard/Resources/uninstall.sh
set -euo pipefail
cd "$(dirname "$0")/.."
# Ad-hoc signing has no Team ID, so hardened runtime's library validation would refuse Sparkle.
xcodebuild -project HandoffGuard.xcodeproj -scheme HandoffGuard -configuration Release \
  -derivedDataPath build/dd ENABLE_HARDENED_RUNTIME=NO build -quiet
APP="/Applications/Handoff Guard.app"
rm -rf "$APP"
ditto "build/dd/Build/Products/Release/Handoff Guard.app" "$APP"
if [[ -f /Library/LaunchAgents/io.github.alexdonh.handoffguard.plist ]]; then
  sudo bash "$APP/Contents/Resources/install.sh"
else
  open "$APP"
fi
