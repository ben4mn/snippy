import AppKit
import SwiftUI

@MainActor
final class RecordingStatusBanner {
    private static var window: NSPanel?
    private static var hideTask: DispatchWorkItem?

    static func show(message: String, isWarning: Bool) {
        hideTask?.cancel()

        let view = RecordingStatusBannerView(message: message, isWarning: isWarning)
        let hostingView = NSHostingView(rootView: view)

        if let existing = window {
            existing.contentView = hostingView
        } else {
            guard let screen = NSScreen.main else { return }

            let width: CGFloat = 460
            let height: CGFloat = 54
            let frame = NSRect(
                x: screen.visibleFrame.midX - width / 2,
                y: screen.visibleFrame.maxY - height - 20,
                width: width,
                height: height
            )

            let panel = NSPanel(
                contentRect: frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .statusBar
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            panel.isReleasedWhenClosed = false
            panel.contentView = hostingView
            window = panel
        }

        window?.alphaValue = 0
        window?.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            window?.animator().alphaValue = 1
        }

        let task = DispatchWorkItem { hide() }
        hideTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: task)
    }

    static func hide() {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            window?.animator().alphaValue = 0
        }, completionHandler: {
            window?.orderOut(nil)
        })
    }
}

private struct RecordingStatusBannerView: View {
    let message: String
    let isWarning: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isWarning ? "exclamationmark.triangle.fill" : "record.circle.fill")
                .foregroundColor(isWarning ? .yellow : .red)
            Text(message)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .foregroundColor(.white)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.black.opacity(0.82))
        )
    }
}
