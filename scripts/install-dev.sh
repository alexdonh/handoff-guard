#!/bin/zsh
# Build an ad-hoc signed pkg and install it, exactly like a user would. Asks for the admin password.
# Undo: sudo bash scripts/uninstall.sh
set -euo pipefail
cd "$(dirname "$0")/.."
unset TEAM_ID
scripts/build-pkg.sh
sudo installer -pkg build/pkg/HandoffGuard-*.pkg -target /
