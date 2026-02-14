import AppKit
import SwiftUI

@MainActor
final class RecordingClickOverlay {
    private static var activeWindows: [NSPanel] = []

    static func showRipple(at point: CGPoint) {
        let size: CGFloat = 120
        let frame = NSRect(
            x: point.x - size / 2,
            y: point.y - size / 2,
            width: size,
            height: size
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
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RecordingClickRippleView())
        window.orderFrontRegardless()

        activeWindows.append(window)

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            window.close()
            activeWindows.removeAll { $0 == window }
        }
    }

    static func hideAll() {
        for window in activeWindows {
            window.close()
        }
        activeWindows.removeAll()
    }
}

private struct RecordingClickRippleView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.9), lineWidth: 2)
                .scaleEffect(animate ? 1.05 : 0.1)
                .opacity(animate ? 0.0 : 0.95)

            Circle()
                .fill(Color.red.opacity(0.25))
                .frame(width: 20, height: 20)
                .scaleEffect(animate ? 0.2 : 1.0)
                .opacity(animate ? 0.0 : 0.9)
        }
        .frame(width: 120, height: 120)
        .onAppear {
            withAnimation(.easeOut(duration: 0.65)) {
                animate = true
            }
        }
    }
}
