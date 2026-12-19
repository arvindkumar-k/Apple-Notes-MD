#!/bin/bash
# Builds NoteMark.app and packs it into a drag-to-install DMG.
#
#   ./scripts/build-dmg.sh
#
# With no settings the app is signed ad-hoc: fine for your own Mac, but other
# people see an "unidentified developer" warning. For a release, set:
#
#   CODESIGN_IDENTITY  "Developer ID Application: Your Name (TEAMID)", or its SHA-1 hash.
#                      Signs the app with the hardened runtime and a secure timestamp.
#   NOTARY_PROFILE     notarytool keychain profile name (xcrun notarytool store-credentials).
#                      When set, the app and the DMG are notarized by Apple and stapled.
#                      Needs CODESIGN_IDENTITY to be a Developer ID Application identity.
#
# Other settings:
#   UPDATE_FEED_URL    GitHub "latest release" API URL used by Check for Updates
#   SKIP_NOTARIZE=1    sign with Developer ID but skip notarization (quick local check)
#
# The settings can also live in scripts/signing.env (git-ignored), for example:
#   CODESIGN_IDENTITY="Developer ID Application: Jane Doe (AB12CD34EF)"
#   NOTARY_PROFILE="notemark"
# Variables already set in the environment win over that file.
#
# See RELEASING.md for the one-time Apple setup and the release checklist.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"

if [ -f "$ROOT/scripts/signing.env" ]; then
    # Only take values the caller hasn't set already.
    _ci="${CODESIGN_IDENTITY-__unset__}"; _np="${NOTARY_PROFILE-__unset__}"
    # shellcheck disable=SC1091
    source "$ROOT/scripts/signing.env"
    [ "$_ci" != "__unset__" ] && CODESIGN_IDENTITY="$_ci"
    [ "$_np" != "__unset__" ] && NOTARY_PROFILE="$_np"
fi

VERSION="$(tr -d '[:space:]' < VERSION)"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
IDENTITY="${CODESIGN_IDENTITY:--}"
PROFILE="${NOTARY_PROFILE:-}"
[ "${SKIP_NOTARIZE:-0}" = "1" ] && PROFILE=""
FEED="${UPDATE_FEED_URL:-https://api.github.com/repos/arvindkumar-k/NoteMark-releases/releases/latest}"
OUT="$ROOT/build"
APP="$OUT/NoteMark.app"
DMG="$OUT/NoteMark-$VERSION.dmg"
ENTITLEMENTS="Resources/NoteMark.entitlements"

fail() { echo "error: $*" >&2; exit 1; }

command -v swift >/dev/null || fail "Swift not found. Install Xcode or run: xcode-select --install"

# ---- Check signing settings before spending time on a build ----------------
if [ "$IDENTITY" != "-" ]; then
    IDENTITIES="$(security find-identity -v -p codesigning)"
    grep -qF -- "$IDENTITY" <<<"$IDENTITIES" || fail "signing identity not found in your keychain: $IDENTITY
Identities you have:
$IDENTITIES"
    MATCH="$(grep -F -- "$IDENTITY" <<<"$IDENTITIES" | head -1)"
    if ! grep -q "Developer ID Application" <<<"$MATCH"; then
        if [ -n "$PROFILE" ]; then
            fail "notarization needs a \"Developer ID Application\" identity, not: $MATCH"
        fi
        echo "warning: \"$IDENTITY\" is not a Developer ID Application identity."
        echo "         The build is fine for testing, but Gatekeeper will reject it on other Macs."
    fi
fi

if [ -n "$PROFILE" ]; then
    [ "$IDENTITY" != "-" ] || fail "NOTARY_PROFILE is set but CODESIGN_IDENTITY is not. Apple only notarizes Developer ID signed apps."
    echo "==> Checking notarytool profile \"$PROFILE\""
    xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1 \
        || fail "notarytool can't use keychain profile \"$PROFILE\". Create it with:
  xcrun notarytool store-credentials \"$PROFILE\" --apple-id <you@example.com> --team-id <TEAMID>
(see RELEASING.md)"
fi

# notarize <file>: submits to Apple, waits, prints the log if it isn't accepted.
notarize() {
    local file="$1" result id status
    result="$(mktemp)"
    echo "    submitting $(basename "$file") (usually 1-5 minutes)"
    if ! xcrun notarytool submit "$file" --keychain-profile "$PROFILE" --wait \
            --output-format json > "$result"; then
        cat "$result" >&2
    fi
    id="$(plutil -extract id raw -o - "$result" 2>/dev/null || true)"
    status="$(plutil -extract status raw -o - "$result" 2>/dev/null || true)"
    rm -f "$result"
    if [ "$status" != "Accepted" ]; then
        echo "error: notarization of $(basename "$file") ended with status: ${status:-unknown}" >&2
        if [ -n "$id" ]; then
            echo "Apple's log for submission $id:" >&2
            xcrun notarytool log "$id" --keychain-profile "$PROFILE" >&2 || true
        fi
        exit 1
    fi
    echo "    accepted ($id)"
}

# ---- Build ------------------------------------------------------------------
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
# Finder metadata or resource forks make codesign fail ("detritus not allowed").
xattr -cr "$APP"

# ---- Sign the app -------------------------------------------------------------
if [ "$IDENTITY" = "-" ]; then
    echo "==> Signing ad-hoc (set CODESIGN_IDENTITY for a Developer ID build)"
    codesign --force --sign - --entitlements "$ENTITLEMENTS" "$APP"
else
    echo "==> Signing with $IDENTITY (hardened runtime)"
    codesign --force --options runtime --timestamp --sign "$IDENTITY" \
        --entitlements "$ENTITLEMENTS" "$APP"
fi
codesign --verify --strict --deep --verbose=1 "$APP"

# ---- Notarize the app, so a copy dragged out of the DMG opens offline too ----
if [ -n "$PROFILE" ]; then
    echo "==> Notarizing NoteMark.app"
    ZIP="$OUT/NoteMark-notarize.zip"
    ditto -c -k --keepParent "$APP" "$ZIP"
    notarize "$ZIP"
    rm -f "$ZIP"
    xcrun stapler staple "$APP"
fi

# ---- DMG ------------------------------------------------------------------------
echo "==> Creating DMG"
STAGE="$OUT/dmg"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/NoteMark.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "NoteMark $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

if [ "$IDENTITY" != "-" ]; then
    echo "==> Signing DMG"
    codesign --force --sign "$IDENTITY" --timestamp "$DMG"
fi

if [ -n "$PROFILE" ]; then
    echo "==> Notarizing DMG"
    notarize "$DMG"
    xcrun stapler staple "$DMG"

    echo "==> Checking Gatekeeper accepts it"
    xcrun stapler validate "$APP"
    xcrun stapler validate "$DMG"
    spctl --assess --type execute --verbose=2 "$APP"
    spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
fi

echo ""
echo "Done: $DMG"
if [ "$IDENTITY" = "-" ]; then
    echo "Signed ad-hoc: other Macs will show an \"unidentified developer\" warning."
elif [ -z "$PROFILE" ]; then
    echo "Signed but not notarized: Gatekeeper on other Macs will still block it."
else
    echo "Signed, notarized and stapled. Ready to publish."
fi
echo "SHA-256: $(shasum -a 256 "$DMG" | cut -d' ' -f1)"
