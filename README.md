# voiceink

A pre-built, free copy of [VoiceInk](https://github.com/Beingpax/VoiceInk) —
macOS dictation app (Whisper-powered, fully offline, global hotkey).

This folder exists so I can install it on any of my Macs without re-paying
the trial and without having to install Xcode + cmake + sit through a 10-min
build every time.

## Why this is needed

VoiceInk's source is GPL v3 — fully free if you build it yourself. But the
official `.dmg` (also what `brew install --cask voiceink` ships) is a 7-day
commercial trial that wants you to pay after a week. The binary in
[`dist/`](./dist) is the same source, built locally with `make local`,
which the project explicitly supports for personal use.

## Install on a new Mac (the common case)

**Just tell Claude Code on the new machine**:

> "There's a tool called voiceink in github.com/mrbear929/tools — install it following INSTALL.md."

It will clone the repo, mount the DMG in `dist/`, copy `VoiceInk.app` into
`/Applications`, strip the quarantine attribute, and tell you what GUI
permissions to grant. The detailed runbook it follows lives at
[`INSTALL.md`](./INSTALL.md).

If you'd rather do it by hand:

```
git clone git@github.com:mrbear929/tools.git
cd tools/voiceink
open dist/VoiceInk-1.76-arm64.dmg
```

Drag `VoiceInk.app` onto the `Applications` shortcut in the DMG window. Done.
**No Xcode, no cmake, no build.**

First launch:
- macOS Gatekeeper may block ad-hoc-signed apps. If so:
  System Settings → Privacy & Security → "Open Anyway".
- Grant **Microphone** + **Accessibility** permissions when prompted
  (Accessibility is what lets it type into any input field).

Then in VoiceInk **Settings**:
- **Language**: `Auto` — required for Chinese/English code-switching.
- **Model** (under AI Models): Whisper Large v3 Turbo. Smaller models botch
  mixed-language audio.
- **Task / Mode**: Transcribe (NOT Translate — Translate forces output to English).
- **AI Enhancement**: off (it routes transcripts through an LLM and can
  silently translate or rewrite).

## Updating to a newer upstream version

Only needed when I actually want a newer feature. Most upstream commits are
polish; the version in `dist/` is fine for everyday use.

On the dev machine (the one with Xcode):

```
./build.sh       # pulls latest upstream into src/, runs make local
./package.sh     # repackages the new .app into dist/VoiceInk-<ver>-<arch>.dmg
git add dist/ && git commit -m "Update VoiceInk to vX.Y" && git push
```

Then on every other Mac: `git pull && open dist/VoiceInk-<new>.dmg`.

## What's in this folder

| File | Purpose |
|---|---|
| `dist/*.dmg` | Pre-built drag-to-Applications installer. **This is the point.** |
| `build.sh` | Clones upstream into `src/`, runs `make local`. Idempotent. |
| `package.sh` | Wraps the built `.app` into a compressed DMG in `dist/`. |
| `src/` | (gitignored) upstream clone, recreated by `build.sh`. |
| `.gitignore` | Keeps the upstream source + build artifacts out of git; keeps `dist/*.dmg` in. |

## Build prerequisites (only needed if you run `build.sh`)

- macOS 14.4+
- **Xcode** (full app from App Store, ~15GB) + run once: `sudo xcodebuild -runFirstLaunch`
- `brew install cmake`

`build.sh` will check both of these and tell you exactly what to do if either
is missing.

## License + redistribution

VoiceInk is GPL v3. The DMG in this repo was built from upstream source at
the commit checked out by `build.sh` at packaging time — anyone wanting the
matching source can get it from `https://github.com/Beingpax/VoiceInk` or by
running `./build.sh` here, which clones the same upstream.
