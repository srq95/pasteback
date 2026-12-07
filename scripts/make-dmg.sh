#!/bin/zsh
# Builds PasteBack (Release) and packages it for a GitHub release:
#   dist/PasteBack-<version>.dmg   the installer (Applications shortcut inside)
#   dist/PasteBack.dmg             the same file under a fixed name
#   dist/appcast.xml               the update feed, signed for Sparkle
# Upload all three to the release.
#
# Usage: scripts/make-dmg.sh
# For testing an update locally:
#   VERSION=0.2.1 BUILD=3 DOWNLOAD_BASE=http://127.0.0.1:8766 scripts/make-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate --quiet
OVERRIDES=()
[[ -n "${VERSION:-}" ]] && OVERRIDES+=("MARKETING_VERSION=$VERSION")
[[ -n "${BUILD:-}" ]] && OVERRIDES+=("CURRENT_PROJECT_VERSION=$BUILD")
xcodebuild -project PasteBack.xcodeproj -scheme PasteBack -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build.noindex build -quiet "${OVERRIDES[@]}"  # Apple Silicon and Intel

APP=build.noindex/Build/Products/Release/PasteBack.app

# Release builds are signed with a self-made "PasteBack Release" certificate
# from the keychain, not a developer's personal one: it contains no email,
# and the same certificate on every release keeps users' Accessibility
# permission working across updates. Set SIGN_IDENTITY to use another.
SIGN_IDENTITY=${SIGN_IDENTITY:-PasteBack Release}
# Inside out, every piece with the same certificate. (--deep doesn't reach
# Sparkle's nested helpers; a framework still signed by another team makes
# macOS refuse to load it, and the app dies at launch.)
sign() { codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$@"; }
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
sign "$SPARKLE/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/XPCServices/Downloader.xpc"
sign "$SPARKLE/Autoupdate"
sign "$SPARKLE/Updater.app"
sign "$APP/Contents/Frameworks/Sparkle.framework"
for bundle in "$APP"/Contents/Resources/*.bundle(N); do sign "$bundle"; done
sign --entitlements PasteBack/PasteBack.entitlements "$APP"
codesign --verify --deep --strict "$APP"
# Nothing may still carry another team's signature.
if codesign -dv --deep "$APP" 2>&1 | grep -q "TeamIdentifier=[A-Z0-9]"; then
  echo "error: part of the app is still signed by another team" >&2; exit 1
fi

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")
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
# The update feed. Sparkle installs an update only if its EdDSA signature
# matches the public key built into the app; the private key is in the
# login keychain (account "pasteback") and never leaves this Mac.
SPARKLE_BIN=build.noindex/SourcePackages/artifacts/sparkle/Sparkle/bin
SIGNATURE=$("$SPARKLE_BIN/sign_update" --account pasteback "$DMG")
DOWNLOAD_BASE=${DOWNLOAD_BASE:-https://github.com/srq95/pasteback/releases/download/v$VERSION}
cat > dist/appcast.xml <<FEED
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>PasteBack</title>
    <item>
      <title>PasteBack $VERSION</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <sparkle:releaseNotesLink>https://github.com/srq95/pasteback/releases/tag/v$VERSION</sparkle:releaseNotesLink>
      <enclosure url="$DOWNLOAD_BASE/PasteBack-$VERSION.dmg" type="application/octet-stream" $SIGNATURE />
    </item>
  </channel>
</rss>
FEED
echo "Created $DMG, dist/PasteBack.dmg ($(du -h "$DMG" | cut -f1)) and dist/appcast.xml (version $VERSION, build $BUILD)"
