#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Builds build/Scrobblemaxx.app with Xcode (Release, universal arm64 + x86_64).
# Usage: [VERSION=1.2] [BUILD_NUMBER=42] scripts/build.sh [arm64|x86_64]   (default: universal)
# VERSION / BUILD_NUMBER override MARKETING_VERSION / CURRENT_PROJECT_VERSION from the Xcode project.
ARCHS="${1:-arm64 x86_64}"
VERSION_SETTINGS=()
if [ -n "${VERSION:-}" ]; then VERSION_SETTINGS+=(MARKETING_VERSION="$VERSION"); fi
if [ -n "${BUILD_NUMBER:-}" ]; then VERSION_SETTINGS+=(CURRENT_PROJECT_VERSION="$BUILD_NUMBER"); fi

DERIVED="build/DerivedData"
xcodebuild -project Scrobblemaxx.xcodeproj -scheme "Scrobblemaxx macOS" \
    -configuration Release -destination "generic/platform=macOS" \
    -derivedDataPath "$DERIVED" \
    ARCHS="$ARCHS" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
    ${VERSION_SETTINGS[@]+"${VERSION_SETTINGS[@]}"} \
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
