#!/bin/zsh
# Builds PasteBack (Release) and packages it as a DMG installer with an
# Applications shortcut, ready to attach to a GitHub release.
# Usage: scripts/make-dmg.sh   →   dist/PasteBack-<version>.dmg
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate --quiet
xcodebuild -project PasteBack.xcodeproj -scheme PasteBack -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build.noindex build -quiet  # Apple Silicon and Intel

APP=build.noindex/Build/Products/Release/PasteBack.app
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
STAGING=$(mktemp -d)
mkdir -p dist
ditto "$APP" "$STAGING/PasteBack.app"
ln -s /Applications "$STAGING/Applications"

DMG="dist/PasteBack-$VERSION.dmg"
rm -f "$DMG"
hdiutil create -volname "PasteBack $VERSION" -srcfolder "$STAGING" -fs HFS+ -format UDZO -ov "$DMG" -quiet
rm -rf "$STAGING" "$APP"
echo "Created $DMG ($(du -h "$DMG" | cut -f1))"
