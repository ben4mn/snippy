@preconcurrency import ScreenCaptureKit
import CoreGraphics

@available(macOS 14.0, *)
@MainActor
final class ScreenshotCapture: CaptureProvider {

    // MARK: - Full Screen

    func captureFullScreen(includeCursor: Bool) async throws -> CGImage {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)

        guard let display = content.displays.first else {
            throw CaptureError.noDisplayFound
        }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.width = display.width * 2
        config.height = display.height * 2
        config.showsCursor = includeCursor
        config.captureResolution = .best

        let image = try await SCScreenshotManager.captureImage(
            contentFilter: filter,
            configuration: config
        )
        return image
    }

    // MARK: - Window

    func captureWindow(
        _ window: SCWindow,
        includeShadow: Bool,
        includeCursor: Bool
    ) async throws -> CGImage {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        config.showsCursor = includeCursor
        config.captureResolution = .best
        config.shouldBeOpaque = !includeShadow

        // Size to window bounds
        if let frame = window.frame as CGRect? {
            config.width = Int(frame.width) * 2
            config.height = Int(frame.height) * 2
        }

        let image = try await SCScreenshotManager.captureImage(
            contentFilter: filter,
            configuration: config
        )
        return image
    }

    // MARK: - Region

    func captureRegion(_ rect: CGRect, includeCursor: Bool) async throws -> CGImage {
        guard rect.width > 0 && rect.height > 0 else {
            throw CaptureError.invalidRegion
        }

        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)

        // Find the display containing this region
        guard let display = content.displays.first(where: { display in
            let displayRect = CGRect(x: 0, y: 0, width: display.width, height: display.height)
            return displayRect.intersects(rect)
        }) ?? content.displays.first else {
            throw CaptureError.noDisplayFound
        }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.showsCursor = includeCursor
        config.captureResolution = .best
        config.sourceRect = rect
        config.width = Int(rect.width) * 2
        config.height = Int(rect.height) * 2

        let image = try await SCScreenshotManager.captureImage(
            contentFilter: filter,
            configuration: config
        )
        return image
    }
}
