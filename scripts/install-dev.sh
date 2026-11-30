#!/bin/zsh
# Build a Release copy (ad-hoc signed) into /Applications. First time: opens it, which runs the
# all-users setup. Already set up: restarts the agent in every logged-in session (admin password).
# Undo: menu › Uninstall HandoffGuard…, or sudo bash HandoffGuard/Resources/uninstall.sh
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project HandoffGuard.xcodeproj -scheme HandoffGuard -configuration Release \
  -derivedDataPath build/dd build -quiet
rm -rf /Applications/HandoffGuard.app
ditto build/dd/Build/Products/Release/HandoffGuard.app /Applications/HandoffGuard.app
if [[ -f /Library/LaunchAgents/io.github.alexdonh.handoffguard.plist ]]; then
  sudo bash /Applications/HandoffGuard.app/Contents/Resources/install.sh
else
  open /Applications/HandoffGuard.app
fi
