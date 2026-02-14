import AppKit

@MainActor
final class RecordingDrawOverlay {
    private static var panel: NSPanel?
    private static var drawingView: RecordingDrawView?

    static func show(in region: CGRect, lineWidth: CGFloat) {
        hide()

        let window = NSPanel(
            contentRect: region,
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

        let view = RecordingDrawView(frame: NSRect(origin: .zero, size: region.size))
        view.lineWidth = lineWidth
        window.contentView = view
        window.orderFrontRegardless()

        panel = window
        drawingView = view
    }

    static func update(strokes: [[CGPoint]], activeStroke: [CGPoint], lineWidth: CGFloat) {
        drawingView?.lineWidth = lineWidth
        drawingView?.strokes = strokes
        drawingView?.activeStroke = activeStroke
        drawingView?.needsDisplay = true
    }

    static func hide() {
        panel?.close()
        panel = nil
        drawingView = nil
    }
}

private final class RecordingDrawView: NSView {
    var strokes: [[CGPoint]] = []
    var activeStroke: [CGPoint] = []
    var lineWidth: CGFloat = 4

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSColor.systemYellow.setStroke()

        for stroke in strokes where stroke.count > 1 {
            let path = NSBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: stroke[0])
            for point in stroke.dropFirst() {
                path.line(to: point)
            }
            path.stroke()
        }

        if activeStroke.count > 1 {
            let path = NSBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: activeStroke[0])
            for point in activeStroke.dropFirst() {
                path.line(to: point)
            }
            path.stroke()
        }
    }
}
