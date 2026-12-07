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

# Release builds are signed with a self-made "PasteBack Release" certificate
# from the keychain, not a developer's personal one: it contains no email,
# and the same certificate on every release keeps users' Accessibility
# permission working across updates. Set SIGN_IDENTITY to use another.
SIGN_IDENTITY=${SIGN_IDENTITY:-PasteBack Release}
codesign --force --deep --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict "$APP"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
STAGING=$(mktemp -d)
mkdir -p dist
ditto "$APP" "$STAGING/PasteBack.app"
ln -s /Applications "$STAGING/Applications"

DMG="dist/PasteBack-$VERSION.dmg"
rm -f "$DMG"
hdiutil create -volname "PasteBack $VERSION" -srcfolder "$STAGING" -fs HFS+ -format UDZO -ov "$DMG" -quiet
codesign --force --timestamp=none --sign "$SIGN_IDENTITY" "$DMG"
rm -rf "$STAGING" "$APP"
# Same file under a fixed name, so this link always gets the newest release:
# https://github.com/srq95/pasteback/releases/latest/download/PasteBack.dmg
cp "$DMG" dist/PasteBack.dmg
echo "Created $DMG and dist/PasteBack.dmg ($(du -h "$DMG" | cut -f1))"
