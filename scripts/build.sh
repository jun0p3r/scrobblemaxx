#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Builds build/Scrobblemaxx.app with Xcode (Release, universal arm64 + x86_64).
# Usage: scripts/build.sh [arm64|x86_64]   (default: universal)
ARCHS="${1:-arm64 x86_64}"

DERIVED="build/DerivedData"
xcodebuild -project Scrobblemaxx.xcodeproj -scheme "Scrobblemaxx macOS" \
    -configuration Release -destination "generic/platform=macOS" \
    -derivedDataPath "$DERIVED" \
    ARCHS="$ARCHS" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
    -quiet build

APP="build/Scrobblemaxx.app"
rm -rf "$APP"
ditto "$DERIVED/Build/Products/Release/Scrobblemaxx.app" "$APP"

# Ad-hoc signature with an identifier-based designated requirement, so macOS privacy
# permissions (Automation, Keychain) survive rebuilds instead of being tied to one binary hash.
xattr -cr "$APP"
codesign --force --sign - --identifier com.fr.LastfmScrobbler \
    -r='designated => identifier "com.fr.LastfmScrobbler"' "$APP"

echo "Built: $APP"
