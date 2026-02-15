# Snippy

<p align="center">
  <strong>A fast, menu bar screenshot and video capture app for macOS.</strong><br/>
  Capture windows, regions, scrolling pages, OCR text, and polished recordings without breaking flow.
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B-black" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-6.0-orange" />
  <img alt="Xcode" src="https://img.shields.io/badge/Xcode-16.0-blue" />
  <img alt="Status" src="https://img.shields.io/badge/status-active-success" />
</p>

## Why Snippy?

Snippy is built for people who capture a lot and need speed, consistency, and clean output.

- One-click capture from the menu bar
- Powerful capture presets with custom global hotkeys
- Built-in editor for annotations and redaction
- Smart recording tools (pause/resume, webcam PiP, click ripples, draw overlays)
- Capture library with search, tags, favorites, and quick sharing
- Step capture templates exportable to Markdown

## Feature Tour

| Area | What you can do |
| --- | --- |
| Screenshots | Region, full-screen, window, and scrolling capture |
| OCR | Grab text from a selected region and copy instantly |
| Video | Record a chosen window with audio controls, pause/resume, max duration, and export options |
| Recording Effects | Burn in webcam overlay, click ripples, and draw annotations |
| Editing | Crop, arrows, shapes, text, callouts, highlights, step numbers, redaction blur, undo/redo |
| Privacy | Auto-detect sensitive text patterns (email/phone/card) for redaction workflows |
| Library | Filter by mode/date, tag items, favorite captures, and reuse captures in templates |
| Sharing | Clipboard, Finder reveal, mail draft, local link copy, webhook with retry |
| Templates | Build process/comparison/timeline docs from step sessions or library captures |

## Quick Start

### Requirements

- macOS 14+
- Xcode 16+
- For video recording: macOS 15+ (ScreenCaptureKit recording APIs)

### Run locally

1. Clone the repo:
   ```bash
   git clone https://github.com/ben4mn/snippy.git
   cd snippy
   ```
2. Open the project:
   ```bash
   open Snippy/Snippy.xcodeproj
   ```
3. Build and run the `Snippy` scheme in Xcode.

## First Launch Checklist

Snippy will guide you, but this is the fastest setup path:

1. Grant `Screen Recording` permission.
2. Grant `Accessibility` permission (for global hotkeys/window focusing).
3. Optional: grant `Microphone` for mic audio in recordings.
4. Optional: grant `Camera` for webcam PiP overlay.
5. Optional: grant `Automation` for browser URL access used by scrolling capture.

## Default Capture Presets

| Action | Default shortcut |
| --- | --- |
| Region | `⌘⇧2` |
| Full Screen | `⌘⇧3` |
| Window | `⌘⇧4` |
| Scrolling | `⌘⇧6` |
| Record Video | `⌘⇧7` |
| OCR | `⌘⇧8` |

All presets are editable in Settings and can be reassigned.

## Output and Storage

- Default output directory: `~/Pictures/Snippy`
- Library data: `~/Library/Application Support/Snippy/library.json`
- Templates: `~/Library/Application Support/Snippy/Templates`

## Developer Workflow

### Build

```bash
cd Snippy
xcodebuild -scheme Snippy -configuration Debug -sdk macosx build
```

### Test

```bash
cd Snippy
xcodebuild -scheme Snippy -configuration Debug -sdk macosx test
```

### Smoke Harness (Phase 2-4)

```bash
./scripts/phase234_smoke.sh
```

## Project Structure

```text
Snippy/
  Sources/
    App/         # app lifecycle, state, hotkeys, presets
    Capture/     # screenshots, recording, window picking, overlays
    Editor/      # annotation editor, renderer, window manager
    Library/     # capture library persistence and filtering
    Processing/  # OCR, image/video post-processing, sensitive data detection
    Sharing/     # share destinations and retry logic
    Templates/   # step capture sessions and markdown template export
    UI/          # menu bar UI, settings, overlays
    Utilities/   # permissions, browser bridge, filesystem helpers
  Tests/         # unit tests
```

## Contributing

1. Create a branch:
   ```bash
   git checkout -b codex/<short-topic>
   ```
2. Make focused changes with tests where possible.
3. Run build/tests before pushing.
4. Open a pull request with a clear summary and validation notes.

## Notes

- Snippy is currently optimized for local-first workflows on macOS.
- If permissions change while the app is running, a relaunch may be required by macOS.
