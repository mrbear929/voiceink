#!/usr/bin/env bash
# Build VoiceInk from source (free, GPL v3) instead of using the trial .dmg.
#
# Why: brew's `voiceink` cask installs the author's commercial build, which
# is a 7-day trial. The GPL source on GitHub is fully free if you build it
# yourself. Both paths produce the same app, but only this one stays free.
#
# Output: ~/Downloads/VoiceInk.app  (per upstream's `make local` convention)
#
# Prerequisites:
#   - Xcode (full app, not just Command Line Tools) — install from App Store
#   - Disk space: ~5GB working, ~15GB peak during whisper.cpp build
#
# Re-run anytime to pull latest upstream and rebuild.

set -euo pipefail

REPO_URL="https://github.com/Beingpax/VoiceInk.git"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/src"

# --- Preflight ----------------------------------------------------------------

echo "==> Checking prerequisites..."

if ! xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
    echo "ERROR: Full Xcode is not active."
    echo ""
    echo "Currently active developer dir: $(xcode-select -p 2>/dev/null || echo 'none')"
    echo ""
    echo "Fix:"
    echo "  1. Install Xcode from the App Store (search 'Xcode')"
    echo "  2. Run: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
    echo "  3. Run: sudo xcodebuild -license accept"
    echo "  4. Re-run this script."
    exit 1
fi

for cmd in git make xcodebuild swift cmake; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: '$cmd' not found in PATH"
        if [ "$cmd" = "cmake" ]; then
            echo "  Install with: brew install cmake"
        fi
        exit 1
    fi
done

echo "    Xcode:    $(xcodebuild -version | head -1)"
echo "    Swift:    $(swift --version 2>&1 | head -1 | sed 's/.*Apple Swift/Apple Swift/')"

# Sanity-check that Xcode's first-launch setup completed. A freshly-installed
# Xcode is missing CoreSimulator.framework until `xcodebuild -runFirstLaunch`
# runs, which causes CMake's Xcode generator to fail compiler detection with a
# misleading "No CMAKE_C_COMPILER could be found" error.
if [ ! -d "/Library/Developer/PrivateFrameworks/CoreSimulator.framework" ]; then
    echo ""
    echo "Xcode first-launch setup hasn't run — system frameworks missing."
    echo "Run this once (it'll prompt for your password):"
    echo "    sudo xcodebuild -runFirstLaunch"
    echo "Then re-run this script."
    exit 1
fi

# --- Clone or update upstream -------------------------------------------------

if [ -d "$SRC_DIR/.git" ]; then
    echo "==> Updating existing source clone at $SRC_DIR"
    git -C "$SRC_DIR" fetch --tags
    git -C "$SRC_DIR" pull --ff-only
else
    echo "==> Cloning $REPO_URL into $SRC_DIR"
    git clone "$REPO_URL" "$SRC_DIR"
fi

CURRENT_TAG="$(git -C "$SRC_DIR" describe --tags --always)"
echo "    At commit/tag: $CURRENT_TAG"

# --- Build --------------------------------------------------------------------

echo "==> Running 'make local' (ad-hoc signed build, no Apple Developer account needed)"
echo "    First run takes 5-15 minutes (builds whisper.cpp XCFramework)."

cd "$SRC_DIR"
make local

# --- Done ---------------------------------------------------------------------

OUT_APP="$HOME/Downloads/VoiceInk.app"
if [ -d "$OUT_APP" ]; then
    echo ""
    echo "==> Build complete: $OUT_APP"
    echo ""
    echo "Next steps:"
    echo "  1. open '$OUT_APP'   (or move it to /Applications first)"
    echo "  2. The first launch may need: System Settings > Privacy & Security > 'Open Anyway'"
    echo "  3. Grant Microphone + Accessibility permissions when prompted"
    echo "  4. In VoiceInk Settings: Language = Auto, model = Large v3 Turbo"
else
    echo ""
    echo "WARNING: build finished but $OUT_APP not found — check make output above."
    exit 1
fi
