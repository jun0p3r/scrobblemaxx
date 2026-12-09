#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# Usage: ./package.sh [arm64|x86_64]   (default: this Mac's architecture)
# Builds Scrobblemaxx.app and wraps it in a branded, unsigned macOS Installer package.
ARCH="${1:-$(uname -m)}"
./build.sh "$ARCH"

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)"
case "$ARCH" in
    arm64)  NAME="Scrobblemaxx-AppleSilicon" ;;
    x86_64) NAME="Scrobblemaxx-Intel" ;;
    *)      echo "Unknown architecture: $ARCH" >&2; exit 1 ;;
esac

WORK="$(mktemp -d)"
mkdir -p "$WORK/root" "$WORK/resources"
ditto build/Scrobblemaxx.app "$WORK/root/Scrobblemaxx.app"

# Always install to /Applications, even if another copy of the app exists elsewhere on disk.
pkgbuild --analyze --root "$WORK/root" "$WORK/component.plist" >/dev/null
/usr/libexec/PlistBuddy -c "Delete :0:BundleIsRelocatable" "$WORK/component.plist" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :0:BundleIsRelocatable bool false" "$WORK/component.plist"

pkgbuild --root "$WORK/root" \
    --component-plist "$WORK/component.plist" \
    --identifier com.fr.LastfmScrobbler \
    --version "$VERSION" \
    --install-location /Applications \
    --scripts installer/scripts \
    "$WORK/Scrobblemaxx-component.pkg" >/dev/null

cp installer/background.tiff installer/welcome.html installer/conclusion.html "$WORK/resources/"
sed -e "s/__ARCH__/$ARCH/" -e "s/__VERSION__/$VERSION/" installer/distribution.xml > "$WORK/distribution.xml"

productbuild --distribution "$WORK/distribution.xml" \
    --resources "$WORK/resources" \
    --package-path "$WORK" \
    "build/$NAME.pkg" >/dev/null

# Branded Finder icon (survives downloads only inside a zip made with ditto).
swift installer/set-file-icon.swift installer/pkg-icon.png "build/$NAME.pkg"
rm -f "build/$NAME.pkg.zip"
(cd build && ditto -c -k --sequesterRsrc "$NAME.pkg" "$NAME.pkg.zip")

rm -rf "$WORK"
echo "Built: build/$NAME.pkg (+ .pkg.zip with custom icon)"
