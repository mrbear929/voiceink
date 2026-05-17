# voiceink

Local build setup for [VoiceInk](https://github.com/Beingpax/VoiceInk) — a
macOS dictation app (Whisper-powered, fully offline) with global hotkey input.

## Why this exists

The `.dmg` distributed on tryvoiceink.com (and via `brew install --cask voiceink`)
is a 7-day commercial trial. The source is GPL v3 and fully free if you build
it yourself — same binary behavior, no license check.

This folder is a thin wrapper:

- `build.sh` — clones upstream into `src/`, runs `make local`, outputs
  `~/Downloads/VoiceInk.app`. Idempotent: re-run to update.
- `.gitignore` — keeps the upstream clone out of this repo (we don't want a
  GPL fork accidentally vendored in).

## One-time setup

1. Install **Xcode** (full app, not just Command Line Tools) from the App Store.
   It's ~15GB.
2. After install, point `xcode-select` at it and accept the license:
   ```
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -license accept
   ```

## Build

```
./build.sh
```

First run takes 5–15 minutes (it builds whisper.cpp's XCFramework). Subsequent
runs only rebuild what changed.

Output: `~/Downloads/VoiceInk.app`. Move to `/Applications` if you want it in
Spotlight / Launchpad.

## First-launch checklist

- macOS Gatekeeper may block ad-hoc-signed apps. If so:
  System Settings → Privacy & Security → "Open Anyway".
- Grant **Microphone** and **Accessibility** permissions (Accessibility is
  what lets it type into any input field).
- In VoiceInk Settings:
  - **Language**: `Auto` (required for Chinese/English code-switching).
  - **Model**: Whisper Large v3 Turbo. Smaller models botch mixed-language audio.
  - **Task / Mode**: Transcribe (NOT Translate — Translate forces output to English).
  - Optionally turn **off** any AI Enhancement / post-processing — those route
    text through an LLM and can silently translate or rewrite.

## Updating

```
./build.sh
```

Pulls the latest upstream tag and rebuilds.

## Uninstalling the trial first (optional)

If you want to free up the `/Applications/VoiceInk.app` slot:

```
brew uninstall --cask voiceink   # if installed via brew
# or just trash /Applications/VoiceInk.app
```

The locally-built copy lives in `~/Downloads/VoiceInk.app` (or wherever you
move it) — it's independent.
