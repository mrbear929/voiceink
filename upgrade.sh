#!/usr/bin/env bash
# One-command VoiceInk upgrade: pull → build → install → package → git push.
#
# Usage:
#   ./upgrade.sh          # pulls latest upstream, builds, installs, packages, commits+pushes
#   ./upgrade.sh --dry    # pulls and builds only, doesn't install or commit
#
# Handles:
#   - Xcode beta compatibility (SWIFT_EXPLICIT_MODULES=NO when needed)
#   - Info.plist version drift (patches from MARKETING_VERSION in project.pbxproj)
#   - Old DMG cleanup in dist/
#   - Git commit + push to remote

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$HERE/src"
DIST="$HERE/dist"
REPO_URL="https://github.com/Beingpax/VoiceInk.git"
DRY_RUN=false

[[ "${1:-}" == "--dry" ]] && DRY_RUN=true

# --- Colors -------------------------------------------------------------------
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}==> $*${NC}"; }
warn()  { echo -e "${YELLOW}    ⚠ $*${NC}"; }
fail()  { echo -e "${RED}ERROR: $*${NC}" >&2; exit 1; }

# --- Preflight ----------------------------------------------------------------
info "Checking prerequisites..."

xcode-select -p 2>/dev/null | grep -q "Xcode.app" \
    || fail "Full Xcode not active. Run: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"

for cmd in git make xcodebuild swift cmake; do
    command -v "$cmd" >/dev/null 2>&1 || fail "'$cmd' not found. $([ "$cmd" = cmake ] && echo 'brew install cmake')"
done

[ -d "/Library/Developer/PrivateFrameworks/CoreSimulator.framework" ] \
    || fail "Xcode first-launch setup missing. Run: sudo xcodebuild -runFirstLaunch"

echo "    Xcode: $(xcodebuild -version | head -1)"

# --- Pull upstream ------------------------------------------------------------
if [ -d "$SRC_DIR/.git" ]; then
    info "Updating source..."
    git -C "$SRC_DIR" fetch --tags
    git -C "$SRC_DIR" pull --ff-only
else
    info "Cloning $REPO_URL..."
    git clone "$REPO_URL" "$SRC_DIR"
fi

NEW_TAG="$(git -C "$SRC_DIR" describe --tags --always)"
info "Source at: $NEW_TAG"

# Extract version from project.pbxproj (the canonical source of truth)
PROJECT_VERSION="$(grep 'MARKETING_VERSION' "$SRC_DIR/VoiceInk.xcodeproj/project.pbxproj" \
    | grep -v '1.0' | head -1 | sed 's/.*= *//;s/;.*//' | tr -d ' ')"
info "Target version: $PROJECT_VERSION"

# --- Build --------------------------------------------------------------------
info "Building (ad-hoc signed, local use)..."

cd "$SRC_DIR"

# Detect Xcode beta explicit-modules bug: if Xcode major version >= 26, disable it.
XCODE_MAJOR="$(xcodebuild -version | head -1 | sed 's/Xcode //' | cut -d. -f1)"
EXTRA_FLAGS=""
if [ "$XCODE_MAJOR" -ge 26 ] 2>/dev/null; then
    warn "Xcode $XCODE_MAJOR detected — disabling SWIFT_EXPLICIT_MODULES (beta workaround)"
    EXTRA_FLAGS="SWIFT_EXPLICIT_MODULES=NO"
fi

# Clean stale module cache if switching Xcode versions
rm -rf .local-build/ModuleCache.noindex

xcodebuild -project VoiceInk.xcodeproj -scheme VoiceInk -configuration Debug \
    -derivedDataPath .local-build \
    -xcconfig LocalBuild.xcconfig \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=YES \
    DEVELOPMENT_TEAM="" \
    CODE_SIGN_ENTITLEMENTS="$SRC_DIR/VoiceInk/VoiceInk.local.entitlements" \
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS=\$(inherited) LOCAL_BUILD" \
    $EXTRA_FLAGS \
    build 2>&1 | tail -5

# Locate built app
BUILT_APP="$(find .local-build/Build/Products/Debug -name 'VoiceInk.app' -maxdepth 1 2>/dev/null || true)"
if [ -z "$BUILT_APP" ]; then
    # Fallback: make local puts it in ~/Downloads
    BUILT_APP="$HOME/Downloads/VoiceInk.app"
fi
[ -d "$BUILT_APP" ] || fail "Build succeeded but VoiceInk.app not found"

# --- Patch version in Info.plist if upstream forgot ---------------------------
PLIST="$BUILT_APP/Contents/Info.plist"
CURRENT_PLIST_VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST" 2>/dev/null || echo "unknown")"

if [ "$CURRENT_PLIST_VER" != "$PROJECT_VERSION" ]; then
    warn "Info.plist says $CURRENT_PLIST_VER but project says $PROJECT_VERSION — patching"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $PROJECT_VERSION" "$PLIST"
    BUNDLE_INT="$(echo "$PROJECT_VERSION" | tr -d '.')"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUNDLE_INT" "$PLIST"
fi

info "Built VoiceInk $PROJECT_VERSION ✓"

if $DRY_RUN; then
    info "Dry run — skipping install, package, and git. App at: $BUILT_APP"
    exit 0
fi

# --- Install ------------------------------------------------------------------
info "Installing to /Applications..."
# Quit VoiceInk if running (graceful)
osascript -e 'quit app "VoiceInk"' 2>/dev/null || true
sleep 1
rm -rf /Applications/VoiceInk.app
ditto "$BUILT_APP" /Applications/VoiceInk.app

# Re-sign with hardened runtime (required for TCC mic/accessibility prompts on macOS 15+)
info "Re-signing with hardened runtime..."
ENTITLEMENTS="$SRC_DIR/VoiceInk/VoiceInk.local.entitlements"
codesign --force --deep --sign - --options runtime --entitlements "$ENTITLEMENTS" /Applications/VoiceInk.app

# Strip quarantine just in case
xattr -dr com.apple.quarantine /Applications/VoiceInk.app 2>/dev/null || true

info "Installed ✓"

# --- Configure settings -------------------------------------------------------
# These survive app replacement (stored in ~/Library/Preferences), but enforce
# them on fresh installs or if someone resets preferences.
info "Enforcing settings..."

BUNDLE_ID="com.prakashjoshipax.VoiceInk"

# Language: Auto (required for Chinese/English code-switching)
defaults write "$BUNDLE_ID" SelectedLanguage -string "auto"

# Model: Whisper Large v3 Turbo (quantized)
defaults write "$BUNDLE_ID" CurrentTranscriptionModel -string "ggml-large-v3-turbo-q5_0"

# AI Enhancement: OFF (prevents LLM rewriting/translating transcripts)
defaults write "$BUNDLE_ID" IsAIEnhancementEnabled -bool false

# Transcription cleanup (punctuation): enabled
defaults write "$BUNDLE_ID" IsTranscriptionCleanupEnabled -bool true

# Audio cleanup: enabled
defaults write "$BUNDLE_ID" IsAudioCleanupEnabled -bool true

# Menu bar only (no dock icon)
defaults write "$BUNDLE_ID" IsMenuBarOnly -bool true

# Disable Sparkle auto-update checks (we manage updates ourselves via this script)
defaults write "$BUNDLE_ID" SUEnableAutomaticChecks -bool false
defaults write "$BUNDLE_ID" SUAutomaticallyUpdate -bool false

info "Settings applied ✓"

# --- Launch at login -----------------------------------------------------------
# VoiceInk uses LaunchAtLogin-Modern (SMAppService). The registration happens
# inside the app when it reads its settings. We just need the app to launch
# once after install. The BTM entry persists across app replacements as long
# as the bundle ID stays the same. If it's missing, launching the app re-registers.
info "Launching VoiceInk (registers login item via SMAppService)..."
open /Applications/VoiceInk.app
sleep 2

# --- TCC permissions reminder -------------------------------------------------
# Microphone + Accessibility + Screen Recording cannot be granted programmatically.
# Check if they might need re-granting (code signature changed).
echo ""
warn "Permissions check — if VoiceInk can't record, re-grant in System Settings:"
warn "  • Privacy & Security → Microphone → VoiceInk ON"
warn "  • Privacy & Security → Accessibility → VoiceInk ON"
warn "  • Privacy & Security → Screen Recording → VoiceInk ON (optional, for context)"
echo ""

# --- Package DMG --------------------------------------------------------------
info "Packaging DMG..."
mkdir -p "$DIST"

# Remove old DMGs
rm -f "$DIST"/VoiceInk-*-arm64.dmg

ARCH="$(uname -m)"
DMG_NAME="VoiceInk-${PROJECT_VERSION}-${ARCH}.dmg"
DMG_PATH="$DIST/$DMG_NAME"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto /Applications/VoiceInk.app "$STAGE/VoiceInk.app"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "VoiceInk" -srcfolder "$STAGE" \
    -fs HFS+ -format UDZO -imagekey zlib-level=9 "$DMG_PATH" >/dev/null

SIZE="$(du -sh "$DMG_PATH" | awk '{print $1}')"
info "DMG: $DMG_PATH ($SIZE) ✓"

# --- Git commit + push --------------------------------------------------------
info "Committing to git..."
cd "$HERE/.."  # tools/ repo root

git add "voiceink/dist/$DMG_NAME"
# Stage removal of old DMGs (if any)
git ls-files --deleted voiceink/dist/ | xargs -r git add

# Update README version reference
if grep -q 'VoiceInk-.*-arm64.dmg' voiceink/README.md; then
    sed -i '' "s/VoiceInk-[0-9.]*-arm64\.dmg/VoiceInk-${PROJECT_VERSION}-arm64.dmg/g" voiceink/README.md
    git add voiceink/README.md
fi

git commit -m "chore(voiceink): upgrade to v${PROJECT_VERSION}

Built from upstream ${NEW_TAG}.
$([ -n "$EXTRA_FLAGS" ] && echo "Workaround: ${EXTRA_FLAGS}")"

git push

info "All done — VoiceInk $PROJECT_VERSION built, installed, packaged, and pushed ✓"
echo ""
echo "Launch: open /Applications/VoiceInk.app"
