@preconcurrency import ScreenCaptureKit
import CoreGraphics

/// Protocol for all capture operations
protocol CaptureProvider {
    func captureFullScreen(includeCursor: Bool) async throws -> CGImage
    func captureWindow(_ window: SCWindow, includeShadow: Bool, includeCursor: Bool) async throws -> CGImage
    func captureRegion(_ rect: CGRect, includeCursor: Bool) async throws -> CGImage
}

/// Errors for capture operations
enum CaptureError: LocalizedError {
    case noDisplayFound
    case noWindowFound
    case captureFailedWithError(Error)
    case invalidRegion
    case permissionDenied
    case screenshotFailed
    case videoRecordingFailed(String)
    case scrollCaptureFailed(String)
    case ocrFailed(String)

    var errorDescription: String? {
        switch self {
        case .noDisplayFound: return "No display found"
        case .noWindowFound: return "No window found"
        case .captureFailedWithError(let error): return "Capture failed: \(error.localizedDescription)"
        case .invalidRegion: return "Invalid capture region"
        case .permissionDenied: return "Screen recording permission denied"
        case .screenshotFailed: return "Screenshot failed"
        case .videoRecordingFailed(let msg): return "Video recording failed: \(msg)"
        case .scrollCaptureFailed(let msg): return "Scroll capture failed: \(msg)"
        case .ocrFailed(let msg): return "OCR failed: \(msg)"
        }
    }
}
