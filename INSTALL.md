# INSTALL.md — agent installation runbook for VoiceInk

This file is written for an AI coding agent (e.g., Claude Code) running on
a fresh Mac. The user will say something like:

> "There's a tool called voiceink — install it following INSTALL.md."

Follow these steps in order. Each step says explicitly whether you should
just do it, or pause for the user.

## 0. Sanity check

Confirm you're on macOS arm64 (Apple Silicon). The DMG in `dist/` is
arm64-only; on Intel Macs it won't run and you should stop and tell the user.

```bash
uname -sm   # expect: Darwin arm64
```

If not arm64, stop and report: "the prebuilt DMG is arm64-only; we'd need
to rebuild from source on this machine".

## 1. Locate the DMG

The repo ships exactly one DMG at a time at `voiceink/dist/VoiceInk-*.dmg`.
Pick the highest version if there are multiple.

```bash
DMG=$(ls -1 voiceink/dist/VoiceInk-*-arm64.dmg 2>/dev/null | sort -V | tail -1)
[ -n "$DMG" ] || { echo "No DMG found in voiceink/dist/"; exit 1; }
echo "Using: $DMG"
```

## 2. Install

VoiceInk has ad-hoc signing. macOS Gatekeeper will block first launch.
Strip the quarantine attribute, copy the .app into /Applications, and
unmount.

```bash
# Mount
MOUNT=$(hdiutil attach "$DMG" -nobrowse -noautoopen | tail -1 | awk '{print $NF}')
[ -d "$MOUNT/VoiceInk.app" ] || { echo "VoiceInk.app not found inside DMG"; exit 1; }

# If a previous VoiceInk is in /Applications, ask the user before replacing
# (overwriting an existing app is a state-mutating action — confirm first).
if [ -d /Applications/VoiceInk.app ]; then
    echo "/Applications/VoiceInk.app already exists. Ask the user whether to overwrite."
    # WAIT for explicit yes before proceeding.
fi

# Copy
ditto "$MOUNT/VoiceInk.app" /Applications/VoiceInk.app

# Strip quarantine so Gatekeeper doesn't block first launch
xattr -cr /Applications/VoiceInk.app

# Unmount
hdiutil detach "$MOUNT" -quiet
```

## 3. Launch + permissions

**DO NOT** run `open /Applications/VoiceInk.app` from your terminal session.

When the agent's terminal is a child of an app like Obsidian, Cursor, VS Code,
or Claude Code, macOS TCC records that parent app as VoiceInk's "responsible
process". TCC then routes VoiceInk's permission requests through the parent's
grants — so the mic/accessibility prompt **never appears**, and clicking
"Request Permission" inside VoiceInk does nothing.

Instead, **stop and tell the user** to launch VoiceInk themselves:

> "VoiceInk is installed. **Launch it from Spotlight** (Cmd+Space → type
> 'VoiceInk' → Enter) — not from this terminal. Then click 'Request
> Permission' in the app and grant these in System Settings:
>
> 1. **Privacy & Security → Microphone** — turn on for VoiceInk
> 2. **Privacy & Security → Accessibility** — turn on for VoiceInk
>    (this is what lets it type into any input field)
>
> Then in VoiceInk's own **Settings**:
> - Language: **Auto** (required for Chinese/English code-switching)
> - Model (under AI Models): download **Whisper Large v3 Turbo**
> - Task / Mode: **Transcribe** (NOT Translate)
> - AI Enhancement: **off**
>
> Tell me when done and I'll verify."

## 4. Verify (after user says they're done)

```bash
# App is installed and runnable
ls -la /Applications/VoiceInk.app/Contents/MacOS/VoiceInk

# Process is running
pgrep -lf "VoiceInk.app/Contents/MacOS/VoiceInk"
```

Don't try to script the permission verification — it's surfaced through
TCC, which sandboxed CLI tools can't reliably read.

## What NOT to do

- **Don't run `open /Applications/VoiceInk.app` from your terminal.** It
  poisons macOS TCC's "responsible process" attribution and the user will
  never see a permission prompt. Have the user launch from Spotlight.
- **Don't `codesign --force --deep` the app.** `make local` produces a
  Debug build with a separate `VoiceInk.debug.dylib`. Re-signing with
  `--deep` gives the dylib a different ad-hoc Team ID than the main binary,
  and dyld then refuses to load it ("Library not loaded ... different Team
  IDs"). The unsigned ad-hoc signature from `make local` is correct as-is.
- **Don't run `./build.sh`** unless the user explicitly asks for an upstream
  upgrade. Building requires Xcode (~15GB) and takes 10+ minutes. The DMG
  in `dist/` is the entire point — use it.
- **Don't `brew install --cask voiceink`** — that installs the 7-day
  commercial trial. The whole reason this folder exists is to avoid that.
- **Don't try to register a license key.** The local build doesn't need one.
