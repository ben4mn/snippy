import AppKit
import SwiftUI

@MainActor
final class RegionSelector {
    private static var overlayWindows: [RegionOverlayWindow] = []

    static func beginSelection(completion: @escaping (CGRect?) -> Void) {
        // Create overlay on each screen
        for screen in NSScreen.screens {
            let window = RegionOverlayWindow(screen: screen, completion: { rect in
                // Defer dismissal so SwiftUI gesture handler can finish cleanly
                // before the hosting view is deallocated
                DispatchQueue.main.async {
                    dismissAll()
                    completion(rect)
                }
            })
            overlayWindows.append(window)
            window.makeKeyAndOrderFront(nil)
        }
    }

    private static func dismissAll() {
        let windows = overlayWindows
        overlayWindows.removeAll()
        for window in windows {
            window.contentView = nil
            window.orderOut(nil)
        }
    }
}

// MARK: - Overlay Window

final class RegionOverlayWindow: NSWindow {
    private let selectionCompletion: (CGRect?) -> Void

    init(screen: NSScreen, completion: @escaping (CGRect?) -> Void) {
        self.selectionCompletion = completion
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )

        self.level = .screenSaver
        self.isOpaque = false
        self.backgroundColor = NSColor.black.withAlphaComponent(0.2)
        self.hasShadow = false
        self.ignoresMouseEvents = false
        self.acceptsMouseMovedEvents = true
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.isReleasedWhenClosed = false

        let contentView = RegionSelectionView(
            screenFrame: screen.frame,
            completion: completion
        )
        self.contentView = NSHostingView(rootView: contentView)

        NSCursor.crosshair.push()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            NSCursor.pop()
            selectionCompletion(nil)
        }
    }
}

// MARK: - Selection View

struct RegionSelectionView: View {
    let screenFrame: CGRect
    let completion: (CGRect?) -> Void

    @State private var startPoint: CGPoint?
    @State private var currentPoint: CGPoint?
    @State private var isDragging = false

    private var selectionRect: CGRect? {
        guard let start = startPoint, let current = currentPoint else { return nil }
        return CGRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.3)

                if let rect = selectionRect {
                    Rectangle()
                        .fill(.clear)
                        .background(Color.white.opacity(0.05))
                        .border(Color.white, width: 1)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)

                    Text("\(Int(rect.width)) × \(Int(rect.height))")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.7))
                        .cornerRadius(4)
                        .position(
                            x: rect.midX,
                            y: min(rect.maxY + 20, geometry.size.height - 20)
                        )
                }

                if !isDragging {
                    Text("Click and drag to select a region. Press Esc to cancel.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.7))
                        .cornerRadius(8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if startPoint == nil {
                            startPoint = value.startLocation
                            isDragging = true
                        }
                        currentPoint = value.location
                    }
                    .onEnded { value in
                        currentPoint = value.location
                        NSCursor.pop()

                        guard let rect = selectionRect, rect.width > 5, rect.height > 5 else {
                            completion(nil)
                            return
                        }

                        let screenRect = CGRect(
                            x: screenFrame.origin.x + rect.origin.x,
                            y: screenFrame.origin.y + rect.origin.y,
                            width: rect.width,
                            height: rect.height
                        )
                        completion(screenRect)
                    }
            )
        }
    }
}
