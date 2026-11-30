#!/bin/zsh
# Build → sign the app → pkg (app + LaunchAgent) → sign, notarize, staple the pkg.
# Output: build/pkg/HandoffGuard-<version>.pkg
#
# Used by .github/workflows/release.yml; runs locally too. Environment:
#   TEAM_ID           Apple team ID; "Developer ID Application" and "Developer ID Installer"
#                     identities must be in a keychain. Unset: ad-hoc app, unsigned pkg, no
#                     notarization. Fine for your own Macs (scripts/install-dev.sh).
#   NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER
#                     App Store Connect API key (CI). Unset: keychain profile $NOTARY_PROFILE
#                     (default handoffguard-notary, from `xcrun notarytool store-credentials`).
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=build/pkg
ROOT="$OUT/root"
rm -rf "$OUT" && mkdir -p "$ROOT/Applications" "$ROOT/Library/LaunchAgents"

SIGN=()
[[ -n "${TEAM_ID:-}" ]] && SIGN=(DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_IDENTITY="Developer ID Application" OTHER_CODE_SIGN_FLAGS=--timestamp)

echo "==> build"
xcodebuild -project HandoffGuard.xcodeproj -scheme HandoffGuard -configuration Release \
  -derivedDataPath build/dd $SIGN build -quiet
APP=build/dd/Build/Products/Release/HandoffGuard.app
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
ditto "$APP" "$ROOT/Applications/HandoffGuard.app"
install -m 644 pkg/io.github.alexdonh.handoffguard.plist "$ROOT/Library/LaunchAgents/"

echo "==> pkg $VERSION"
# Not relocatable: otherwise Installer "upgrades" any other copy with this bundle ID wherever it is,
# and the LaunchAgent's Program path no longer points at it.
codesign --verify --strict "$ROOT/Applications/HandoffGuard.app"
pkgbuild --analyze --root "$ROOT" "$OUT/component.plist" >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO "$OUT/component.plist"
pkgbuild --root "$ROOT" --component-plist "$OUT/component.plist" --scripts pkg/scripts \
  --identifier io.github.alexdonh.handoffguard.pkg --version "$VERSION" --install-location / "$OUT/component.pkg"

PKG="$OUT/HandoffGuard-$VERSION.pkg"
if [[ -z "${TEAM_ID:-}" ]]; then
  productbuild --package "$OUT/component.pkg" "$PKG"
  echo "Built $PKG (unsigned)"
  exit 0
fi

productbuild --sign "Developer ID Installer" --timestamp --package "$OUT/component.pkg" "$PKG"
echo "==> notarize"
# --wait can return 0 for a rejected submission; the stapler call after it fails instead.
if [[ -n "${NOTARY_KEY_PATH:-}" ]]; then
  xcrun notarytool submit "$PKG" --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER" --wait
else
  xcrun notarytool submit "$PKG" --keychain-profile "${NOTARY_PROFILE:-handoffguard-notary}" --wait
fi
xcrun stapler staple "$PKG"
spctl -a -t install -v "$PKG"
echo "Built $PKG"
