#!/usr/bin/env bash
# Package VoiceInk.app into a drag-to-Applications DMG and drop it in dist/.
#
# Run this AFTER ./build.sh finishes successfully, or any time after you've
# moved the locally-built VoiceInk.app to /Applications.
#
# Output: dist/VoiceInk-<version>-<arch>.dmg

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST="$HERE/dist"
mkdir -p "$DIST"

# --- Locate the .app -----------------------------------------------------------
# Prefer /Applications (the post-install location), fall back to ~/Downloads
# (the raw `make local` output before the user moves it).
if [ -d "/Applications/VoiceInk.app" ]; then
    SRC_APP="/Applications/VoiceInk.app"
elif [ -d "$HOME/Downloads/VoiceInk.app" ]; then
    SRC_APP="$HOME/Downloads/VoiceInk.app"
else
    echo "ERROR: VoiceInk.app not found in /Applications or ~/Downloads."
    echo "Run ./build.sh first."
    exit 1
fi

# --- Read version + arch -------------------------------------------------------
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
    "$SRC_APP/Contents/Info.plist" 2>/dev/null || echo "unknown")"
ARCH="$(uname -m)"
DMG_NAME="VoiceInk-${VERSION}-${ARCH}.dmg"
DMG_PATH="$DIST/$DMG_NAME"

echo "==> Source:  $SRC_APP"
echo "    Version: $VERSION"
echo "    Arch:    $ARCH"
echo "    Output:  $DMG_PATH"

# --- Stage --------------------------------------------------------------------
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

ditto "$SRC_APP" "$STAGE/VoiceInk.app"
ln -s /Applications "$STAGE/Applications"

# --- Build DMG ----------------------------------------------------------------
rm -f "$DMG_PATH"

# UDZO = compressed read-only — smallest, what every drag-to-install DMG uses.
hdiutil create \
    -volname "VoiceInk" \
    -srcfolder "$STAGE" \
    -fs HFS+ \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_PATH"

# --- Done ---------------------------------------------------------------------
SIZE="$(du -sh "$DMG_PATH" | awk '{print $1}')"
echo ""
echo "==> Done: $DMG_PATH ($SIZE)"
echo ""
echo "To install on a new machine:"
echo "  open '$DMG_PATH'"
echo "  # then drag VoiceInk.app onto the Applications shortcut in the DMG window"
