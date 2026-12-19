#!/bin/bash
# Builds NoteMark.app and packs it into a drag-to-install DMG.
#
#   ./scripts/build-dmg.sh
#
# Optional environment:
#   CODESIGN_IDENTITY  "Developer ID Application: …" (default: ad-hoc signing "-")
#   NOTARY_PROFILE     notarytool keychain profile; when set, the DMG is notarized and stapled
#   UPDATE_FEED_URL    GitHub "latest release" API URL used by Check for Updates
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
VERSION="$(tr -d '[:space:]' < VERSION)"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
IDENTITY="${CODESIGN_IDENTITY:--}"
FEED="${UPDATE_FEED_URL:-https://api.github.com/repos/arvindkumar-k/NoteMark-releases/releases/latest}"
OUT="$ROOT/build"
APP="$OUT/NoteMark.app"
DMG="$OUT/NoteMark-$VERSION.dmg"

command -v swift >/dev/null || { echo "Swift not found. Install Xcode or run: xcode-select --install"; exit 1; }

echo "==> Compiling (release)"
if swift build -c release --arch arm64 --arch x86_64 >/dev/null 2>&1; then
    BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
    echo "    universal binary (Apple silicon + Intel)"
else
    echo "    universal build needs full Xcode; building for this Mac only"
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
fi

echo "==> Assembling NoteMark.app"
rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/NoteMark" "$APP/Contents/MacOS/NoteMark"
sed -e "s|__VERSION__|$VERSION|g" -e "s|__BUILD__|$BUILD_NUMBER|g" -e "s|__FEED__|$FEED|g" \
    Resources/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

ICONSET="$OUT/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    sips -z $size $size Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

echo "==> Signing ($IDENTITY)"
if [ "$IDENTITY" = "-" ]; then
    codesign --force --sign - --entitlements Resources/NoteMark.entitlements "$APP"
else
    codesign --force --options runtime --timestamp --sign "$IDENTITY" \
        --entitlements Resources/NoteMark.entitlements "$APP"
fi
codesign --verify --strict "$APP"

echo "==> Creating DMG"
STAGE="$OUT/dmg"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "NoteMark $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

if [ "$IDENTITY" != "-" ]; then
    codesign --force --sign "$IDENTITY" --timestamp "$DMG"
fi
if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "==> Notarizing"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
fi

echo ""
echo "Done: $DMG"
