# Snippy Phase 2-4 Execution Loop

Status date: 2026-02-14

## Done
- [x] Capture presets persisted with dynamic hotkeys.
- [x] Preset runtime overrides wired for cursor/editor/countdown behavior.
- [x] Preset modifier configuration exposed in Settings (cmd/shift/option/control).
- [x] Step capture model and template document generation added.
- [x] Step capture now records click sequence events (global/local mouse down).
- [x] Template persistence store added (`.snippytemplate`) with markdown export.
- [x] Template editor UI supports title/footer edits, step add/delete, and step reorder with renumbering.
- [x] Library persistence store added and capture writes integrated.
- [x] Recents/video post-actions now hydrate from datastore-backed library on launch.
- [x] Added template layout modes (`process/comparison/timeline`) including library-to-template generation.
- [x] Added macOS unit-test target (`SnippyTests`) and expanded it to 25 passing tests across presets/editor/library/templates/share/video-post/step-capture/sensitive-data logic.
- [x] Added `VideoPostProcessor` unit tests for click-ripple event sanitization.
- [x] Added microphone input picker + live level meter in Video settings.
- [x] Added max recording duration with auto-stop and remaining-time indicator.
- [x] Added confirmation flow for cancel-recording.
- [x] Share destination framework with clipboard/finder/mail/webhook/link added.
- [x] Share manager now retries failed destinations and reports attempt counts.
- [x] Recording controls expanded with pause/resume/cancel and in-session indicator.
- [x] Video post-processing added (GIF export + quick trim).
- [x] Interactive trim dialog added for custom start/end video trimming.
- [x] Added `scripts/phase234_smoke.sh` harness for build/wiring checks + manual validation prompts.
- [x] Added webcam PiP burn-in pipeline for saved video exports.
- [x] Added smoke harness flakiness pass (repeat full test run).

## In Progress
- [ ] Validate pause/resume segment merge across long recordings and audio on/off matrix.
- [ ] Validate template export links with missing/deleted captures.
- [ ] Validate large-library filter/tag responsiveness (>1k records).
- [ ] Validate interactive trim workflow across edge ranges.
- [x] Add webcam picture-in-picture overlay recording option.
- [x] Add on-record cursor/click effect burn-in.
- [x] Add draw-on-screen annotations during recording.

## Next Loop Queue
1. Run manual smoke matrix:
   - Region/full/window/scroll/OCR presets from hotkeys.
   - Recording with and without mic/system audio.
   - Pause/resume/stop/cancel paths.
2. Add detailed share error panel in settings (URL, status, timestamp, retry button).
3. Extend smoke harness with deterministic data fixtures for library-filter and template-renumber assertions.
4. Validate webcam PiP burn-in sync across pause/resume segment merges.
5. Harden webcam burn-in failure fallback behavior (keep base export, surface warning).

## Verification Commands
```bash
cd /Users/ben/Documents/1_Projects/snippy/Snippy
xcodebuild -scheme Snippy -configuration Debug -sdk macosx -derivedDataPath .deriveddata build
```
