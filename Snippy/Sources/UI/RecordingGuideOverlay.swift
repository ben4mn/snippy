import AppKit
import SwiftUI

@MainActor
final class RecordingGuideOverlay {
    private static var frameWindow: NSPanel?
    private static var countdownWindow: NSPanel?

    static func prepareForRecording(in region: CGRect, countdownSeconds: Int) async {
        showFrame(in: region)

        guard countdownSeconds > 0 else {
            return
        }

        for value in stride(from: countdownSeconds, through: 1, by: -1) {
            showCountdown(value: value, in: region)
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }

        hideCountdown()
    }

    static func showFrame(in region: CGRect) {
        hideFrame()

        let frame = region.integral
        let window = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.level = .statusBar
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RecordingFrameView())
        window.orderFrontRegardless()
        frameWindow = window
    }

    static func hideAll() {
        hideCountdown()
        hideFrame()
    }

    private static func showCountdown(value: Int, in region: CGRect) {
        hideCountdown()

        let size = NSSize(width: 120, height: 120)
        let frame = NSRect(
            x: region.midX - size.width / 2,
            y: region.midY - size.height / 2,
            width: size.width,
            height: size.height
        )

        let window = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.level = .statusBar
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RecordingCountdownView(value: value))
        window.orderFrontRegardless()
        countdownWindow = window
    }

    private static func hideFrame() {
        frameWindow?.close()
        frameWindow = nil
    }

    private static func hideCountdown() {
        countdownWindow?.close()
        countdownWindow = nil
    }
}

private struct RecordingFrameView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .strokeBorder(Color.red.opacity(0.95), lineWidth: 2)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                    .padding(2)
            )
            .background(Color.clear)
    }
}

private struct RecordingCountdownView: View {
    let value: Int

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.82))
                .overlay(
                    Circle()
                        .stroke(Color.red.opacity(0.9), lineWidth: 3)
                )

            VStack(spacing: 2) {
                Text("\(value)")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundColor(.white)

                Text("REC")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.red.opacity(0.95))
            }
        }
        .frame(width: 120, height: 120)
    }
}
