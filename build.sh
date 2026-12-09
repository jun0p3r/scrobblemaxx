#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# Usage: ./build.sh [arm64|x86_64]   (default: this Mac's architecture)
ARCH_FLAGS=()
if [ -n "${1:-}" ]; then ARCH_FLAGS=(--arch "$1"); fi

swift build -c release "${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}"
BIN="$(swift build -c release "${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}" --show-bin-path)/Scrobblemaxx"

APP="build/Scrobblemaxx.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/Scrobblemaxx"
cp Info.plist "$APP/Contents/Info.plist"

# App icon + accent color: compile the Icon Composer icon and asset catalog (needs Xcode 26+).
mkdir -p "$APP/Contents/Resources"
PARTIAL_PLIST="$(mktemp -d)/assets.plist"
xcrun actool "$PWD/Resources/MusicScrobbler.icon" "$PWD/Resources/Assets.xcassets" \
    --compile "$PWD/$APP/Contents/Resources" \
    --app-icon MusicScrobbler --accent-color AccentColor \
    --platform macosx --target-device mac --minimum-deployment-target 13.0 \
    --output-partial-info-plist "$PARTIAL_PLIST" >/dev/null
for key in CFBundleIconFile CFBundleIconName NSAccentColorName; do
    value="$(/usr/libexec/PlistBuddy -c "Print :$key" "$PARTIAL_PLIST")"
    /usr/libexec/PlistBuddy -c "Delete :$key" "$APP/Contents/Info.plist" 2>/dev/null || true
    /usr/libexec/PlistBuddy -c "Add :$key string $value" "$APP/Contents/Info.plist"
done
# Strip extended attributes (Finder/iCloud metadata) that codesign rejects.
xattr -cr "$APP"

# Ad-hoc signature with an identifier-based designated requirement, so macOS privacy
# permissions (Automation, Keychain) survive rebuilds instead of being tied to one binary hash.
codesign --force --sign - --identifier com.fr.LastfmScrobbler \
    -r='designated => identifier "com.fr.LastfmScrobbler"' "$APP"

echo "Built: $APP"
