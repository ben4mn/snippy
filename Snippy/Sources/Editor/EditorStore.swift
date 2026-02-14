import AppKit
import CoreGraphics
import SwiftUI

@MainActor
final class EditorStore: ObservableObject {
    @Published var document: EditorDocument
    @Published var activeTool: EditorTool = .move
    @Published var selectedLayerID: UUID?
    @Published var zoomScale: CGFloat = 1
    @Published var currentStyle: LayerStyle = .default
    @Published var stylePresets: [EditorTool: LayerStyle] = [:]

    private(set) var undoStack: [EditorDocument] = []
    private(set) var redoStack: [EditorDocument] = []
    private var nextStepNumber = 1
    private var interactiveSnapshot: EditorDocument?
    private let ocrEngine = OCREngine()

    init(image: CGImage, sourceMode: CaptureMode) {
        let pngData = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) ?? Data()
        self.document = EditorDocument(
            id: UUID(),
            baseImagePNGData: pngData,
            layers: [],
            canvasSize: CGSize(width: image.width, height: image.height),
            metadata: EditorMetadata(
                createdAt: Date(),
                sourceModeRawValue: sourceMode.rawValue,
                sourceAppName: nil
            ),
            history: []
        )

        for tool in EditorTool.allCases {
            stylePresets[tool] = .default
        }
    }

    var sortedLayers: [AnyCanvasLayer] {
        document.layers.sorted { $0.zIndex < $1.zIndex }
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    func baseImage() -> CGImage? {
        Self.cgImage(fromPNGData: document.baseImagePNGData)
    }

    func performMutation(summary: String, _ mutation: () -> Void) {
        let before = document
        mutation()
        document.history.append(EditorHistoryEntry(timestamp: Date(), summary: summary))
        undoStack.append(before)
        redoStack.removeAll()
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        let current = document
        document = previous
        redoStack.append(current)
        selectedLayerID = nil
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        let current = document
        document = next
        undoStack.append(current)
        selectedLayerID = nil
    }

    func addLayer(from start: CGPoint, to end: CGPoint) {
        let frame = normalizedRect(from: start, to: end)
        let z = (document.layers.map(\.zIndex).max() ?? 0) + 1
        let style = stylePresets[activeTool] ?? currentStyle

        performMutation(summary: "Add \(activeTool.displayName)") {
            let layer: AnyCanvasLayer
            switch activeTool {
            case .shape:
                layer = .shape(ShapeLayer(zIndex: z, frame: frame, kind: .rectangle, style: style))
            case .arrow:
                layer = .arrow(ArrowLayer(zIndex: z, frame: frame, style: style))
            case .text:
                let textFrame = frame.width < 30 || frame.height < 20
                    ? CGRect(x: start.x, y: start.y, width: 180, height: 40)
                    : frame
                layer = .text(TextLayer(zIndex: z, frame: textFrame, text: "Text", style: style))
            case .callout:
                layer = .callout(CalloutLayer(zIndex: z, frame: frame, text: "Callout", style: style))
            case .blur:
                layer = .blur(BlurLayer(zIndex: z, frame: frame, style: style))
            case .step:
                let size: CGFloat = 38
                let stepFrame = CGRect(x: start.x, y: start.y, width: size, height: size)
                layer = .step(StepLayer(zIndex: z, frame: stepFrame, stepNumber: nextStepNumber, style: style))
                nextStepNumber += 1
            case .highlight:
                layer = .highlight(HighlightLayer(zIndex: z, frame: frame, style: style))
            case .move, .crop:
                return
            }
            document.layers.append(layer)
            selectedLayerID = layer.id
        }
    }

    func updateSelectedLayerFrame(by delta: CGSize) {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        var layer = document.layers[index]
        layer.frame = layer.frame.offsetBy(dx: delta.width, dy: delta.height)
        document.layers[index] = layer
    }

    func beginInteractiveEdit() {
        if interactiveSnapshot == nil {
            interactiveSnapshot = document
        }
    }

    func commitInteractiveEdit(summary: String) {
        guard let before = interactiveSnapshot else { return }
        interactiveSnapshot = nil
        undoStack.append(before)
        redoStack.removeAll()
        document.history.append(EditorHistoryEntry(timestamp: Date(), summary: summary))
    }

    func resizeSelectedLayer(to frame: CGRect) {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Resize layer") {
            var layer = document.layers[index]
            layer.frame = frame
            document.layers[index] = layer
        }
    }

    func deleteSelectedLayer() {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Delete layer") {
            document.layers.remove(at: index)
            self.selectedLayerID = nil
        }
    }

    func duplicateSelectedLayer() {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Duplicate layer") {
            var duplicated = document.layers[index]
            duplicated.frame = duplicated.frame.offsetBy(dx: 14, dy: -14)
            duplicated.zIndex = (document.layers.map(\.zIndex).max() ?? 0) + 1
            document.layers.append(duplicated.withNewID())
            self.selectedLayerID = document.layers.last?.id
        }
    }

    func bringSelectedForward() {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Bring Forward") {
            document.layers[index].zIndex += 1
            normalizeZIndexes()
        }
    }

    func sendSelectedBackward() {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Send Backward") {
            document.layers[index].zIndex = max(document.layers[index].zIndex - 1, 0)
            normalizeZIndexes()
        }
    }

    func applyStylePreset(for tool: EditorTool) {
        if let preset = stylePresets[tool] {
            currentStyle = preset
        }
    }

    func saveCurrentStylePreset(for tool: EditorTool) {
        stylePresets[tool] = currentStyle
    }

    func applyCurrentStyleToSelection() {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Apply style") {
            document.layers[index] = document.layers[index].applyingStyle(currentStyle)
        }
    }

    func updateSelectedText(_ text: String) {
        guard let selectedLayerID else { return }
        guard let index = document.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }

        performMutation(summary: "Edit text") {
            document.layers[index] = document.layers[index].withText(text)
        }
    }

    func applyCrop(_ cropRect: CGRect) {
        guard let base = baseImage() else { return }
        let bounded = cropRect.intersection(CGRect(origin: .zero, size: document.canvasSize))
        guard bounded.width > 10, bounded.height > 10 else { return }

        guard let cropped = base.cropping(to: bounded.integral) else { return }
        guard let pngData = NSBitmapImageRep(cgImage: cropped).representation(using: .png, properties: [:]) else { return }

        performMutation(summary: "Crop image") {
            document.baseImagePNGData = pngData
            document.canvasSize = CGSize(width: cropped.width, height: cropped.height)
            document.layers = document.layers.compactMap { layer in
                var shifted = layer
                shifted.frame = shifted.frame.offsetBy(dx: -bounded.minX, dy: -bounded.minY)
                guard shifted.frame.intersects(CGRect(origin: .zero, size: document.canvasSize)) else {
                    return nil
                }
                return shifted
            }
            selectedLayerID = nil
        }
    }

    func flattenedImage() -> CGImage? {
        EditorRenderer.render(document: document)
    }

    func copyFlattenedToClipboard() {
        guard let image = flattenedImage() else { return }
        let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([nsImage])
    }

    func saveFlattenedImage(to url: URL, format: ImageFormat, jpegQuality: Double = 0.9) {
        guard let image = flattenedImage() else { return }
        ImageProcessor.save(image, to: url, format: format, jpegQuality: jpegQuality)
    }

    func saveProject(to url: URL) throws {
        try ProjectSerializer.save(document: document, to: url)
    }

    func autoRedactSensitiveContent() {
        guard let base = baseImage() else { return }
        let regions = SensitiveDataDetector.detectSensitiveRegions(in: base, ocrEngine: ocrEngine)
        guard !regions.isEmpty else { return }

        performMutation(summary: "Auto redact sensitive data") {
            var nextZ = (document.layers.map(\.zIndex).max() ?? 0) + 1
            for region in regions {
                let layer = BlurLayer(
                    zIndex: nextZ,
                    frame: region,
                    style: LayerStyle(
                        strokeHex: "#000000FF",
                        fillHex: "#000000FF",
                        lineWidth: 1,
                        opacity: 1,
                        fontSize: 12
                    )
                )
                document.layers.append(.blur(layer))
                nextZ += 1
            }
        }
    }

    static func makeStore(fromProjectURL url: URL) throws -> EditorStore {
        let document = try ProjectSerializer.load(from: url)
        guard let base = Self.cgImage(fromPNGData: document.baseImagePNGData) else {
            throw NSError(domain: "Snippy.Editor", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid base image"])
        }
        let store = EditorStore(image: base, sourceMode: .region)
        store.document = document
        return store
    }

    private func normalizeZIndexes() {
        let sorted = document.layers.sorted { $0.zIndex < $1.zIndex }
        document.layers = sorted.enumerated().map { index, element in
            var item = element
            item.zIndex = index
            return item
        }
    }

    private func normalizedRect(from start: CGPoint, to end: CGPoint) -> CGRect {
        let minX = min(start.x, end.x)
        let minY = min(start.y, end.y)
        let width = abs(start.x - end.x)
        let height = abs(start.y - end.y)
        return CGRect(
            x: minX,
            y: minY,
            width: max(width, 20),
            height: max(height, 20)
        )
    }

    private static func cgImage(fromPNGData data: Data) -> CGImage? {
        guard let image = NSImage(data: data) else { return nil }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}

private extension AnyCanvasLayer {
    func withNewID() -> AnyCanvasLayer {
        switch self {
        case .shape(var layer):
            layer.id = UUID()
            return .shape(layer)
        case .text(var layer):
            layer.id = UUID()
            return .text(layer)
        case .callout(var layer):
            layer.id = UUID()
            return .callout(layer)
        case .blur(var layer):
            layer.id = UUID()
            return .blur(layer)
        case .step(var layer):
            layer.id = UUID()
            return .step(layer)
        case .image(var layer):
            layer.id = UUID()
            return .image(layer)
        case .arrow(var layer):
            layer.id = UUID()
            return .arrow(layer)
        case .highlight(var layer):
            layer.id = UUID()
            return .highlight(layer)
        }
    }

    func applyingStyle(_ style: LayerStyle) -> AnyCanvasLayer {
        switch self {
        case .shape(var layer):
            layer.style = style
            return .shape(layer)
        case .text(var layer):
            layer.style = style
            return .text(layer)
        case .callout(var layer):
            layer.style = style
            return .callout(layer)
        case .blur(var layer):
            layer.style = style
            return .blur(layer)
        case .step(var layer):
            layer.style = style
            return .step(layer)
        case .image(var layer):
            layer.style = style
            return .image(layer)
        case .arrow(var layer):
            layer.style = style
            return .arrow(layer)
        case .highlight(var layer):
            layer.style = style
            return .highlight(layer)
        }
    }

    func withText(_ text: String) -> AnyCanvasLayer {
        switch self {
        case .text(var layer):
            layer.text = text
            return .text(layer)
        case .callout(var layer):
            layer.text = text
            return .callout(layer)
        default:
            return self
        }
    }
}
