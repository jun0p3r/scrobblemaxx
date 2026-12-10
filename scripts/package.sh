#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Builds the app, then wraps it in an unsigned installer that installs to /Applications.
# Usage: scripts/package.sh [version]   (default: CFBundleShortVersionString from macOS/Info.plist)
scripts/build.sh

APP="build/Scrobblemaxx.app"
VERSION="${1:-$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")}"
PKG="build/Scrobblemaxx-$VERSION.pkg"

# Stage the app in its own root and turn off bundle relocation, so the installer always
# writes to /Applications instead of "upgrading" a stray copy elsewhere (e.g. build/).
ROOT="$(mktemp -d)"
COMPONENTS="$(mktemp -d)/components.plist"
ditto "$APP" "$ROOT/Scrobblemaxx.app"
pkgbuild --analyze --root "$ROOT" "$COMPONENTS" >/dev/null
# Older pkgbuild versions emit the key; newer ones omit it.
/usr/libexec/PlistBuddy -c "Set :0:BundleIsRelocatable false" "$COMPONENTS" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :0:BundleIsRelocatable bool false" "$COMPONENTS"

pkgbuild --root "$ROOT" --component-plist "$COMPONENTS" \
    --install-location /Applications \
    --identifier com.fr.LastfmScrobbler.pkg --version "$VERSION" \
    "$PKG"

echo "Packaged: $PKG"
