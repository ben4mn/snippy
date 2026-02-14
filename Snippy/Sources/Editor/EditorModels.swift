import AppKit
import CoreGraphics
import Foundation

enum EditorTool: String, CaseIterable, Identifiable, Codable {
    case move
    case crop
    case text
    case arrow
    case shape
    case callout
    case blur
    case step
    case highlight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .move: return "Move"
        case .crop: return "Crop"
        case .text: return "Text"
        case .arrow: return "Arrow"
        case .shape: return "Shape"
        case .callout: return "Callout"
        case .blur: return "Redact"
        case .step: return "Step"
        case .highlight: return "Highlight"
        }
    }

    var symbolName: String {
        switch self {
        case .move: return "cursorarrow"
        case .crop: return "crop"
        case .text: return "textformat"
        case .arrow: return "arrow.up.right"
        case .shape: return "square"
        case .callout: return "text.bubble"
        case .blur: return "eye.slash"
        case .step: return "number.circle"
        case .highlight: return "highlighter"
        }
    }
}

protocol CanvasLayer: Identifiable, Codable {
    var id: UUID { get }
    var zIndex: Int { get set }
    var frame: CGRect { get set }
}

struct LayerStyle: Codable, Hashable {
    var strokeHex: String = "#FF3B30"
    var fillHex: String = "#00000000"
    var lineWidth: CGFloat = 3
    var opacity: Double = 1
    var fontSize: CGFloat = 18

    static let `default` = LayerStyle()
}

enum ShapeKind: String, Codable, CaseIterable {
    case rectangle
    case roundedRectangle
    case ellipse
}

struct ShapeLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var kind: ShapeKind
    var style: LayerStyle
}

struct TextLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var text: String
    var style: LayerStyle
}

struct CalloutLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var text: String
    var style: LayerStyle
}

struct BlurLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var style: LayerStyle
}

struct StepLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var stepNumber: Int
    var style: LayerStyle
}

struct ImageLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var imagePNGData: Data
    var style: LayerStyle
}

struct ArrowLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var style: LayerStyle
}

struct HighlightLayer: CanvasLayer {
    var id = UUID()
    var zIndex: Int
    var frame: CGRect
    var style: LayerStyle
}

enum AnyCanvasLayer: Identifiable, Codable {
    case shape(ShapeLayer)
    case text(TextLayer)
    case callout(CalloutLayer)
    case blur(BlurLayer)
    case step(StepLayer)
    case image(ImageLayer)
    case arrow(ArrowLayer)
    case highlight(HighlightLayer)

    var id: UUID {
        switch self {
        case .shape(let layer): return layer.id
        case .text(let layer): return layer.id
        case .callout(let layer): return layer.id
        case .blur(let layer): return layer.id
        case .step(let layer): return layer.id
        case .image(let layer): return layer.id
        case .arrow(let layer): return layer.id
        case .highlight(let layer): return layer.id
        }
    }

    var zIndex: Int {
        get {
            switch self {
            case .shape(let layer): return layer.zIndex
            case .text(let layer): return layer.zIndex
            case .callout(let layer): return layer.zIndex
            case .blur(let layer): return layer.zIndex
            case .step(let layer): return layer.zIndex
            case .image(let layer): return layer.zIndex
            case .arrow(let layer): return layer.zIndex
            case .highlight(let layer): return layer.zIndex
            }
        }
        set {
            switch self {
            case .shape(var layer): layer.zIndex = newValue; self = .shape(layer)
            case .text(var layer): layer.zIndex = newValue; self = .text(layer)
            case .callout(var layer): layer.zIndex = newValue; self = .callout(layer)
            case .blur(var layer): layer.zIndex = newValue; self = .blur(layer)
            case .step(var layer): layer.zIndex = newValue; self = .step(layer)
            case .image(var layer): layer.zIndex = newValue; self = .image(layer)
            case .arrow(var layer): layer.zIndex = newValue; self = .arrow(layer)
            case .highlight(var layer): layer.zIndex = newValue; self = .highlight(layer)
            }
        }
    }

    var frame: CGRect {
        get {
            switch self {
            case .shape(let layer): return layer.frame
            case .text(let layer): return layer.frame
            case .callout(let layer): return layer.frame
            case .blur(let layer): return layer.frame
            case .step(let layer): return layer.frame
            case .image(let layer): return layer.frame
            case .arrow(let layer): return layer.frame
            case .highlight(let layer): return layer.frame
            }
        }
        set {
            switch self {
            case .shape(var layer): layer.frame = newValue; self = .shape(layer)
            case .text(var layer): layer.frame = newValue; self = .text(layer)
            case .callout(var layer): layer.frame = newValue; self = .callout(layer)
            case .blur(var layer): layer.frame = newValue; self = .blur(layer)
            case .step(var layer): layer.frame = newValue; self = .step(layer)
            case .image(var layer): layer.frame = newValue; self = .image(layer)
            case .arrow(var layer): layer.frame = newValue; self = .arrow(layer)
            case .highlight(var layer): layer.frame = newValue; self = .highlight(layer)
            }
        }
    }

    var displayName: String {
        switch self {
        case .shape: return "Shape"
        case .text: return "Text"
        case .callout: return "Callout"
        case .blur: return "Redact"
        case .step: return "Step"
        case .image: return "Image"
        case .arrow: return "Arrow"
        case .highlight: return "Highlight"
        }
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case payload
    }

    private enum LayerType: String, Codable {
        case shape
        case text
        case callout
        case blur
        case step
        case image
        case arrow
        case highlight
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(LayerType.self, forKey: .type)
        switch type {
        case .shape: self = .shape(try container.decode(ShapeLayer.self, forKey: .payload))
        case .text: self = .text(try container.decode(TextLayer.self, forKey: .payload))
        case .callout: self = .callout(try container.decode(CalloutLayer.self, forKey: .payload))
        case .blur: self = .blur(try container.decode(BlurLayer.self, forKey: .payload))
        case .step: self = .step(try container.decode(StepLayer.self, forKey: .payload))
        case .image: self = .image(try container.decode(ImageLayer.self, forKey: .payload))
        case .arrow: self = .arrow(try container.decode(ArrowLayer.self, forKey: .payload))
        case .highlight: self = .highlight(try container.decode(HighlightLayer.self, forKey: .payload))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .shape(let layer):
            try container.encode(LayerType.shape, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .text(let layer):
            try container.encode(LayerType.text, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .callout(let layer):
            try container.encode(LayerType.callout, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .blur(let layer):
            try container.encode(LayerType.blur, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .step(let layer):
            try container.encode(LayerType.step, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .image(let layer):
            try container.encode(LayerType.image, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .arrow(let layer):
            try container.encode(LayerType.arrow, forKey: .type)
            try container.encode(layer, forKey: .payload)
        case .highlight(let layer):
            try container.encode(LayerType.highlight, forKey: .type)
            try container.encode(layer, forKey: .payload)
        }
    }
}

struct EditorHistoryEntry: Identifiable, Codable {
    var id = UUID()
    var timestamp: Date
    var summary: String
}

struct EditorMetadata: Codable {
    var createdAt: Date
    var sourceModeRawValue: String
    var sourceAppName: String?
}

struct EditorDocument: Identifiable, Codable {
    var id: UUID
    var baseImagePNGData: Data
    var layers: [AnyCanvasLayer]
    var canvasSize: CGSize
    var metadata: EditorMetadata
    var history: [EditorHistoryEntry]
}

protocol EditorCommand {
    var summary: String { get }
    func apply(to document: inout EditorDocument)
    func revert(to document: inout EditorDocument)
}

struct LayerMutationCommand: EditorCommand {
    let summary: String
    let before: EditorDocument
    let after: EditorDocument

    func apply(to document: inout EditorDocument) {
        document = after
    }

    func revert(to document: inout EditorDocument) {
        document = before
    }
}

enum ProjectSerializer {
    private static let jsonFileName = "document.json"

    static func save(document: EditorDocument, to url: URL) throws {
        let packageURL = packageURL(from: url)
        if FileManager.default.fileExists(atPath: packageURL.path) {
            try FileManager.default.removeItem(at: packageURL)
        }

        try FileManager.default.createDirectory(at: packageURL, withIntermediateDirectories: true)
        let jsonURL = packageURL.appendingPathComponent(jsonFileName)
        let data = try JSONEncoder.snippyPretty.encode(document)
        try data.write(to: jsonURL, options: .atomic)
    }

    static func load(from url: URL) throws -> EditorDocument {
        let packageURL = packageURL(from: url)
        let jsonURL = packageURL.appendingPathComponent(jsonFileName)
        let data = try Data(contentsOf: jsonURL)
        return try JSONDecoder.snippy.decode(EditorDocument.self, from: data)
    }

    private static func packageURL(from url: URL) -> URL {
        if url.pathExtension.lowercased() == "snippy" {
            return url
        }
        return url.deletingPathExtension().appendingPathExtension("snippy")
    }
}

private extension JSONEncoder {
    static var snippyPretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var snippy: JSONDecoder {
        JSONDecoder()
    }
}
