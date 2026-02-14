import CoreGraphics
import Foundation

enum RecordingOverlayPosition: String, CaseIterable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    var displayName: String {
        switch self {
        case .topLeft: return "Top Left"
        case .topRight: return "Top Right"
        case .bottomLeft: return "Bottom Left"
        case .bottomRight: return "Bottom Right"
        }
    }
}

enum RecordingOverlaySizePreset: String, CaseIterable {
    case small
    case medium
    case large

    var displayName: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    var widthRatio: CGFloat {
        switch self {
        case .small: return 0.18
        case .medium: return 0.24
        case .large: return 0.32
        }
    }
}

enum RecordingOverlayShape: String, CaseIterable {
    case roundedRect
    case circle

    var displayName: String {
        switch self {
        case .roundedRect: return "Rounded Rectangle"
        case .circle: return "Circle"
        }
    }
}

struct RecordingClickEvent: Codable, Equatable {
    let timestamp: TimeInterval
    let normalizedX: Double
    let normalizedY: Double
}

struct RecordingDrawPoint: Codable, Equatable {
    let timestamp: TimeInterval
    let normalizedX: Double
    let normalizedY: Double
}

struct RecordingDrawStroke: Codable, Equatable {
    var points: [RecordingDrawPoint]
}
