import AppKit
import SwiftUI

@MainActor
final class CapturePreview {
    private static var toastWindow: NSWindow?
    private static var hideTask: DispatchWorkItem?

    @MainActor
    static func showToast(result: CaptureResult) {
        hideTask?.cancel()

        let view = ToastView(result: result, onDismiss: { hide() })
        let hostingView = NSHostingView(rootView: view)

        if let window = toastWindow {
            window.contentView = hostingView
        } else {
            guard let screen = NSScreen.main else { return }

            let toastWidth: CGFloat = 300
            let toastHeight: CGFloat = 80
            let padding: CGFloat = 20

            let frame = NSRect(
                x: screen.visibleFrame.maxX - toastWidth - padding,
                y: screen.visibleFrame.maxY - toastHeight - padding,
                width: toastWidth,
                height: toastHeight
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
            window.contentView = hostingView

            toastWindow = window
        }

        toastWindow?.orderFrontRegardless()
        toastWindow?.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            toastWindow?.animator().alphaValue = 1
        }

        // Auto-hide after 4 seconds
        let task = DispatchWorkItem { hide() }
        hideTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: task)
    }

    @MainActor
    static func hide() {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            toastWindow?.animator().alphaValue = 0
        }, completionHandler: {
            toastWindow?.orderOut(nil)
        })
    }
}

// MARK: - Toast View

struct ToastView: View {
    let result: CaptureResult
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let thumbnail = result.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 50, height: 50)
                    .cornerRadius(6)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.secondary.opacity(0.2))
                    .frame(width: 50, height: 50)
                    .overlay {
                        Image(systemName: iconName)
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(titleText)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)

                Text(subtitleText)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.1), lineWidth: 0.5)
        )
    }

    private var iconName: String {
        switch result.mode {
        case .video: return "video.fill"
        case .ocr: return "text.viewfinder"
        default: return "photo"
        }
    }

    private var titleText: String {
        switch result.mode {
        case .fullScreen: return "Full Screen Captured"
        case .window: return "Window Captured"
        case .region: return "Region Captured"
        case .scrolling: return "Scrolling Capture Complete"
        case .video: return "Recording Saved"
        case .ocr: return "Text Extracted"
        }
    }

    private var subtitleText: String {
        if let text = result.extractedText {
            return "\(text.count) characters copied to clipboard"
        }
        return "Copied to clipboard"
    }
}
