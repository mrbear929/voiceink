#!/usr/bin/env bash
# Apply standard VoiceInk settings. Run after install or any time settings drift.
#
# What it configures:
#   - Language: Auto (Chinese/English code-switching)
#   - Model: Whisper Large v3 Turbo (quantized)
#   - AI Enhancement: OFF
#   - Transcription/audio cleanup: ON
#   - Menu bar only (no dock icon)
#   - Auto-update checks: OFF (we manage updates via upgrade.sh)
#   - Launch at login: triggers by launching the app (SMAppService)
#
# What it CANNOT do (requires manual GUI interaction):
#   - Grant Microphone permission
#   - Grant Accessibility permission
#   - Grant Screen Recording permission

set -euo pipefail

BUNDLE_ID="com.prakashjoshipax.VoiceInk"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}==> $*${NC}"; }
warn()  { echo -e "${YELLOW}    ⚠ $*${NC}"; }

info "Applying VoiceInk settings..."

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

# Disable Sparkle auto-update checks (we manage updates via upgrade.sh)
defaults write "$BUNDLE_ID" SUEnableAutomaticChecks -bool false
defaults write "$BUNDLE_ID" SUAutomaticallyUpdate -bool false

info "Settings written ✓"

# DO NOT auto-launch via `open` — see upgrade.sh for full explanation.
# When run from a terminal embedded in another app (Obsidian, Cursor, etc.),
# `open` causes TCC to attribute VoiceInk's permission grants to the parent
# app, suppressing the mic/accessibility prompts permanently.
echo ""
if ! pgrep -qf "VoiceInk.app/Contents/MacOS/VoiceInk"; then
    warn "VoiceInk is not running. Launch it manually from Spotlight (Cmd+Space → 'VoiceInk')."
    warn "Do NOT launch via terminal commands — that breaks macOS permission attribution."
else
    info "VoiceInk is running ✓"
fi

echo ""
warn "Required permissions in System Settings → Privacy & Security:"
warn "  • Microphone → VoiceInk"
warn "  • Accessibility → VoiceInk"
warn "  • Screen Recording → VoiceInk (optional, for context enhancement)"
echo ""
info "Done"
