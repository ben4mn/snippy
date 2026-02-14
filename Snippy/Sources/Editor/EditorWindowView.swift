import AppKit
import SwiftUI

struct EditorWindowView: View {
    @StateObject private var store: EditorStore
    @State private var drawingStart: CGPoint?
    @State private var draftRect: CGRect?
    @State private var cropRect: CGRect?
    @State private var dragOffsets: [UUID: CGSize] = [:]
    @State private var editableText = ""

    private let colorChoices = ["#FF3B30", "#007AFF", "#34C759", "#FF9500", "#FFD60A", "#FFFFFF", "#000000", "#00000000"]

    init(store: EditorStore) {
        _store = StateObject(wrappedValue: store)
    }

    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            Divider()
            HSplitView {
                canvasArea
                sidebar
                    .frame(minWidth: 280, idealWidth: 300, maxWidth: 360)
            }
        }
        .frame(minWidth: 980, minHeight: 620)
        .onChange(of: store.selectedLayerID) { _, _ in
            editableText = selectedTextValue
        }
    }

    private var topToolbar: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(EditorTool.allCases) { tool in
                        Button {
                            store.activeTool = tool
                            store.applyStylePreset(for: tool)
                            draftRect = nil
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tool.symbolName)
                                Text(tool.displayName)
                            }
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(store.activeTool == tool ? Color.accentColor.opacity(0.18) : Color.clear)
                            .cornerRadius(7)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
            }

            HStack(spacing: 8) {
                Button("Undo") { store.undo() }
                    .disabled(!store.canUndo)
                Button("Redo") { store.redo() }
                    .disabled(!store.canRedo)

                Divider().frame(height: 16)

                Button("Copy Flattened") { store.copyFlattenedToClipboard() }
                Button("Save PNG") { saveFlattened(format: .png) }
                Button("Save JPG") { saveFlattened(format: .jpg) }
                Button("Save Project") { saveProject() }
                Button("Open Project") { openProject() }
                Button("Auto Redact") { store.autoRedactSensitiveContent() }

                if let cropRect, store.activeTool == .crop {
                    Divider().frame(height: 16)
                    Button("Apply Crop") {
                        store.applyCrop(cropRect)
                        self.cropRect = nil
                        self.draftRect = nil
                    }
                    .foregroundColor(.orange)
                }

                Spacer()

                Text("Zoom")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Slider(value: $store.zoomScale, in: 0.5...3, step: 0.05)
                    .frame(width: 140)
                Text("\(Int(store.zoomScale * 100))%")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .frame(width: 44)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var canvasArea: some View {
        ScrollView([.horizontal, .vertical]) {
            ZStack(alignment: .topLeading) {
                if let baseImage = store.baseImage() {
                    Image(nsImage: NSImage(cgImage: baseImage, size: .zero))
                        .resizable()
                        .frame(width: store.document.canvasSize.width, height: store.document.canvasSize.height)
                } else {
                    Rectangle()
                        .fill(Color.black.opacity(0.8))
                        .frame(width: store.document.canvasSize.width, height: store.document.canvasSize.height)
                }

                ForEach(store.sortedLayers) { layer in
                    layerView(for: layer)
                        .frame(width: layer.frame.width, height: layer.frame.height)
                        .position(x: layer.frame.midX, y: layer.frame.midY)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.selectedLayerID = layer.id
                        }
                        .overlay {
                            if store.selectedLayerID == layer.id {
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                            }
                        }
                        .gesture(layerDragGesture(layerID: layer.id))
                }

                if let rect = activeDraftRect {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(store.activeTool == .crop ? Color.orange : Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
            }
            .frame(
                width: store.document.canvasSize.width,
                height: store.document.canvasSize.height,
                alignment: .topLeading
            )
            .scaleEffect(store.zoomScale, anchor: .topLeading)
            .padding(30)
            .background(Color.black.opacity(0.08))
            .gesture(drawingGesture)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            GroupBox("Layers") {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(store.sortedLayers.reversed()) { layer in
                            HStack {
                                Text(layer.displayName)
                                    .font(.system(size: 12, weight: .medium))
                                Spacer()
                                Text("#\(layer.zIndex)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(store.selectedLayerID == layer.id ? Color.accentColor.opacity(0.15) : Color.clear)
                            .cornerRadius(6)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                store.selectedLayerID = layer.id
                            }
                        }
                    }
                }
                .frame(height: 220)

                HStack(spacing: 8) {
                    Button("Delete") { store.deleteSelectedLayer() }
                        .disabled(store.selectedLayerID == nil)
                    Button("Duplicate") { store.duplicateSelectedLayer() }
                        .disabled(store.selectedLayerID == nil)
                    Button("Forward") { store.bringSelectedForward() }
                        .disabled(store.selectedLayerID == nil)
                    Button("Backward") { store.sendSelectedBackward() }
                        .disabled(store.selectedLayerID == nil)
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
                .font(.caption)
            }

            GroupBox("Style") {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Stroke", selection: $store.currentStyle.strokeHex) {
                        ForEach(colorChoices, id: \.self) { hex in
                            HStack {
                                LayerSwatch(hex: hex)
                                Text(hex)
                            }.tag(hex)
                        }
                    }

                    Picker("Fill", selection: $store.currentStyle.fillHex) {
                        ForEach(colorChoices, id: \.self) { hex in
                            HStack {
                                LayerSwatch(hex: hex)
                                Text(hex)
                            }.tag(hex)
                        }
                    }

                    HStack {
                        Text("Line")
                        Slider(value: $store.currentStyle.lineWidth, in: 1...16, step: 1)
                    }
                    HStack {
                        Text("Opacity")
                        Slider(value: $store.currentStyle.opacity, in: 0.1...1, step: 0.05)
                    }
                    HStack {
                        Text("Font")
                        Slider(value: $store.currentStyle.fontSize, in: 10...56, step: 1)
                    }

                    HStack(spacing: 8) {
                        Button("Apply to Selected") { store.applyCurrentStyleToSelection() }
                            .disabled(store.selectedLayerID == nil)
                        Button("Save Preset") { store.saveCurrentStylePreset(for: store.activeTool) }
                        Button("Load Preset") { store.applyStylePreset(for: store.activeTool) }
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.accentColor)
                    .font(.caption)
                }
            }

            if selectedTextEditable {
                GroupBox("Text") {
                    VStack(alignment: .leading, spacing: 8) {
                        TextEditor(text: $editableText)
                            .font(.system(size: 12))
                            .frame(height: 80)
                            .border(Color.secondary.opacity(0.25))
                        Button("Apply Text") {
                            store.updateSelectedText(editableText)
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.accentColor)
                        .font(.caption)
                    }
                }
            }

            Spacer()
        }
        .padding(12)
    }

    private func layerView(for layer: AnyCanvasLayer) -> some View {
        switch layer {
        case .shape(let shape):
            return AnyView(
                RoundedRectangle(cornerRadius: shape.kind == .roundedRectangle ? 10 : 0)
                    .fill(Color(nsColor: NSColor(hex: shape.style.fillHex)).opacity(shape.style.opacity))
                    .overlay(
                        RoundedRectangle(cornerRadius: shape.kind == .roundedRectangle ? 10 : 0)
                            .stroke(Color(nsColor: NSColor(hex: shape.style.strokeHex)), lineWidth: shape.style.lineWidth)
                    )
            )
        case .text(let text):
            return AnyView(
                Text(text.text)
                    .font(.system(size: text.style.fontSize, weight: .semibold))
                    .foregroundColor(Color(nsColor: NSColor(hex: text.style.strokeHex)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(4)
            )
        case .callout(let callout):
            return AnyView(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: NSColor(hex: callout.style.fillHex)).opacity(max(callout.style.opacity, 0.35)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color(nsColor: NSColor(hex: callout.style.strokeHex)), lineWidth: callout.style.lineWidth)
                    )
                    .overlay(
                        Text(callout.text)
                            .font(.system(size: callout.style.fontSize, weight: .semibold))
                            .foregroundColor(Color(nsColor: NSColor(hex: callout.style.strokeHex)))
                            .padding(8),
                        alignment: .topLeading
                    )
            )
        case .blur:
            return AnyView(
                Rectangle()
                    .fill(Color.black.opacity(0.85))
                    .overlay(
                        Text("REDACTED")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                    )
            )
        case .step(let step):
            return AnyView(
                Circle()
                    .fill(Color(nsColor: NSColor(hex: step.style.strokeHex)))
                    .overlay(
                        Text("\(step.stepNumber)")
                            .font(.system(size: max(step.style.fontSize, 14), weight: .bold))
                            .foregroundColor(.white)
                    )
            )
        case .image(let image):
            if let nsImage = NSImage(data: image.imagePNGData) {
                return AnyView(
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFill()
                )
            }
            return AnyView(Rectangle().fill(Color.secondary.opacity(0.2)))
        case .arrow(let arrow):
            return AnyView(
                ArrowShape()
                    .stroke(Color(nsColor: NSColor(hex: arrow.style.strokeHex)), lineWidth: max(arrow.style.lineWidth, 2))
            )
        case .highlight:
            return AnyView(Rectangle().fill(Color.yellow.opacity(0.35)))
        }
    }

    private func layerDragGesture(layerID: UUID) -> some Gesture {
        DragGesture()
            .onChanged { value in
                guard store.activeTool == .move, store.selectedLayerID == layerID else { return }
                store.beginInteractiveEdit()
                let previous = dragOffsets[layerID, default: .zero]
                let delta = CGSize(
                    width: value.translation.width - previous.width,
                    height: value.translation.height - previous.height
                )
                dragOffsets[layerID] = value.translation
                store.updateSelectedLayerFrame(by: delta)
            }
            .onEnded { _ in
                guard store.activeTool == .move, store.selectedLayerID == layerID else { return }
                dragOffsets[layerID] = .zero
                store.commitInteractiveEdit(summary: "Move layer")
            }
    }

    private var drawingGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard store.activeTool != .move else { return }
                if drawingStart == nil {
                    drawingStart = value.startLocation
                }
                let start = drawingStart ?? value.startLocation
                draftRect = normalizedRect(start: start, end: value.location)
            }
            .onEnded { value in
                guard store.activeTool != .move else { return }
                let start = drawingStart ?? value.startLocation
                let rect = normalizedRect(start: start, end: value.location)
                drawingStart = nil

                if store.activeTool == .crop {
                    cropRect = rect
                    draftRect = nil
                    return
                }

                store.addLayer(from: start, to: value.location)
                draftRect = nil
            }
    }

    private var activeDraftRect: CGRect? {
        cropRect ?? draftRect
    }

    private var selectedTextEditable: Bool {
        guard let selectedLayer = store.document.layers.first(where: { $0.id == store.selectedLayerID }) else {
            return false
        }
        switch selectedLayer {
        case .text, .callout:
            return true
        default:
            return false
        }
    }

    private var selectedTextValue: String {
        guard let selectedLayer = store.document.layers.first(where: { $0.id == store.selectedLayerID }) else {
            return ""
        }
        switch selectedLayer {
        case .text(let layer):
            return layer.text
        case .callout(let layer):
            return layer.text
        default:
            return ""
        }
    }

    private func normalizedRect(start: CGPoint, end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: max(abs(start.x - end.x), 20),
            height: max(abs(start.y - end.y), 20)
        )
    }

    private func saveFlattened(format: ImageFormat) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format == .png ? .png : .jpeg]
        panel.nameFieldStringValue = "Snippy_edited.\(format.fileExtension)"
        if panel.runModal() == .OK, let url = panel.url {
            store.saveFlattenedImage(to: url, format: format)
        }
    }

    private func saveProject() {
        let panel = NSSavePanel()
        panel.allowedFileTypes = ["snippy"]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "Snippy_Project.snippy"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.saveProject(to: url)
            } catch {
                showError("Failed to save project", error: error)
            }
        }
    }

    private func openProject() {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["snippy"]
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            EditorWindowManager.shared.openProject(at: url)
        }
    }

    private func showError(_ title: String, error: Error) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.runModal()
    }
}

private struct ArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - 12, y: rect.maxY - 4))
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.maxY - 12))
        return path
    }
}

private struct LayerSwatch: View {
    let hex: String

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color(nsColor: NSColor(hex: hex)))
            .frame(width: 14, height: 14)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.black.opacity(0.25), lineWidth: 0.5)
            )
    }
}
