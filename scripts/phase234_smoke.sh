#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_DIR="$ROOT/Snippy"

echo "== Snippy Phase 2-4 Smoke Harness =="
echo "Workspace: $ROOT"

echo
echo "[1/5] Build check"
cd "$APP_DIR"
xcodebuild -scheme Snippy -configuration Debug -sdk macosx -derivedDataPath .deriveddata build >/tmp/snippy_phase234_build.log
tail -n 10 /tmp/snippy_phase234_build.log

echo
echo "[2/5] Unit tests"
xcodebuild -scheme Snippy -configuration Debug -sdk macosx -derivedDataPath .deriveddata test >/tmp/snippy_phase234_test.log
tail -n 12 /tmp/snippy_phase234_test.log

echo
echo "[3/5] Repeat unit tests (flakiness check)"
xcodebuild -scheme Snippy -configuration Debug -sdk macosx -derivedDataPath .deriveddata test >/tmp/snippy_phase234_test_repeat.log
tail -n 12 /tmp/snippy_phase234_test_repeat.log

echo
echo "[4/5] Feature wiring checks"
cd "$ROOT"
rg -n "trimLastVideoInteractively|promptTrimRange|startStepClickMonitoring|recordStepClick" Snippy/Sources/App/AppState.swift
rg -n "selectableKeyCodes|modifierToggle|hotkeyConflicts" Snippy/Sources/App/CapturePresets.swift Snippy/Sources/UI/SettingsView.swift
rg -n "destinationID|lastAttemptCount|Retry Last Destination|timestamp|effectiveMaxAttempts|retryDelayNanoseconds" Snippy/Sources/Sharing/ShareFramework.swift Snippy/Sources/UI/SettingsView.swift Snippy/Sources/UI/MenuBarView.swift
rg -n "microphoneDeviceID|AudioInputMonitor|Input Level" Snippy/Sources/App/AppState.swift Snippy/Sources/Capture/VideoRecorder.swift Snippy/Sources/Capture/AudioInputMonitor.swift Snippy/Sources/UI/SettingsView.swift
rg -n "CaptureLibraryDateFilter|dateFilter|Date\"\, selection" Snippy/Sources/Library/CaptureLibraryStore.swift Snippy/Sources/UI/SettingsView.swift
rg -n "recordingWebcamOverlayEnabled|recordingWebcamBurnInEnabled|RecordingWebcamOverlay|burnInWebcamOverlay|recordingClickEffectsEnabled|burnInClickRipples|RecordingClickOverlay" Snippy/Sources/App/AppState.swift Snippy/Sources/UI/SettingsView.swift Snippy/Sources/Processing/VideoPostProcessor.swift Snippy/Sources/UI/RecordingWebcamOverlay.swift Snippy/Sources/UI/RecordingClickOverlay.swift
rg -n "recordingDrawEffectsEnabled|recordRecordingDrawEvent|RecordingDrawOverlay|burnInDrawStrokes|Enable draw annotations" Snippy/Sources/App/AppState.swift Snippy/Sources/UI/SettingsView.swift Snippy/Sources/UI/RecordingDrawOverlay.swift Snippy/Sources/Processing/VideoPostProcessor.swift

echo
echo "[5/5] Manual validation checklist"
cat <<'EOF'
- Verify preset hotkeys with custom modifiers from Settings > Presets.
- Start Step Capture, click through a short flow, finish, then edit/reorder steps in Settings > Templates.
- Record video, then use "Trim Last Video..." with a custom start/end range and confirm output file.
- Trigger a failing webhook share and verify retry/error metadata in Settings > Library > Share.
- In Settings > Video, switch microphone input and verify live input meter responds.
- In Settings > Video, enable webcam overlay and click effects, then verify final recording shows click ripple burn-in.
- In Settings > Video, enable draw annotations, hold Option and drag while recording, and verify strokes appear in the exported video.
EOF

echo
echo "Smoke harness completed."
