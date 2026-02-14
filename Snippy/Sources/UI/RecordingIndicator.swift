import AppKit
import SwiftUI

@MainActor
final class RecordingIndicator {
    private static var indicatorWindow: NSWindow?

    @MainActor
    static func show(appState: AppState) {
        guard let screen = NSScreen.main else { return }

        let view = RecordingIndicatorView(appState: appState)
        let hostingView = NSHostingView(rootView: view)

        let width: CGFloat = 220
        let height: CGFloat = 40
        let padding: CGFloat = 20

        let frame = NSRect(
            x: screen.visibleFrame.midX - width / 2,
            y: screen.visibleFrame.maxY - height - padding,
            width: width,
            height: height
        )

        let window = NSPanel(
            contentRect: frame,
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.collectionBehavior = [.canJoinAllSpaces, .transient]
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.contentView = hostingView
        window.orderFrontRegardless()

        indicatorWindow = window
    }

    @MainActor
    static func hide() {
        indicatorWindow?.close()
        indicatorWindow = nil
    }
}

// MARK: - Recording Indicator View

struct RecordingIndicatorView: View {
    @ObservedObject var appState: AppState
    @State private var isPulsing = false

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(appState.isRecordingPaused ? .orange : .red)
                .frame(width: 10, height: 10)
                .scaleEffect(isPulsing ? 1.2 : 0.8)
                .animation(
                    .easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                    value: isPulsing
                )

            Text(formatDuration(appState.recordingDuration))
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(.white)

            if let remaining = appState.recordingRemainingDuration {
                Text("(\(formatDuration(remaining)) left)")
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundColor(.white.opacity(0.8))
            }

            if appState.recordingDrawEffectsEnabled {
                Image(systemName: appState.isRecordingDrawModeActive ? "pencil.tip.crop.circle.fill" : "pencil.tip.crop.circle")
                    .font(.system(size: 11))
                    .foregroundColor(appState.isRecordingDrawModeActive ? .yellow : .white.opacity(0.8))
                    .help("Hold Option and drag to draw")
            }

            Button {
                Task {
                    if appState.isRecordingPaused {
                        await appState.resumeRecording()
                    } else {
                        await appState.pauseRecording()
                    }
                }
            } label: {
                Image(systemName: appState.isRecordingPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.white)
            }
            .buttonStyle(.plain)

            Button {
                Task { await appState.stopRecording() }
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.white)
            }
            .buttonStyle(.plain)

            Button {
                Task { await appState.cancelRecording(confirm: true) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.8))
        .cornerRadius(20)
        .onAppear { isPulsing = true }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
