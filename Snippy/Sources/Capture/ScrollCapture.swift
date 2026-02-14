import AppKit
import WebKit

@MainActor
final class ScrollCapture: NSObject {
    private var webView: WKWebView?
    private var completionHandler: ((Result<CGImage, Error>) -> Void)?

    @MainActor
    func captureFullPage(url: URL) async throws -> CGImage {
        return try await withCheckedThrowingContinuation { continuation in
            let config = WKWebViewConfiguration()
            config.suppressesIncrementalRendering = true

            let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1440, height: 900), configuration: config)
            webView.navigationDelegate = self
            self.webView = webView
            self.completionHandler = { result in
                continuation.resume(with: result)
            }

            webView.load(URLRequest(url: url))
        }
    }

    @MainActor
    private func captureFullContent() {
        guard let webView else {
            completionHandler?(.failure(CaptureError.scrollCaptureFailed("WebView not available")))
            return
        }

        // Get full content size
        webView.evaluateJavaScript("""
            JSON.stringify({
                width: Math.max(document.body.scrollWidth, document.documentElement.scrollWidth),
                height: Math.max(document.body.scrollHeight, document.documentElement.scrollHeight)
            })
        """) { [weak self] result, error in
            guard let self else { return }

            if let error {
                self.completionHandler?(.failure(error))
                return
            }

            guard let jsonString = result as? String,
                  let data = jsonString.data(using: .utf8),
                  let size = try? JSONDecoder().decode(ContentSize.self, from: data) else {
                self.completionHandler?(.failure(CaptureError.scrollCaptureFailed("Failed to get content size")))
                return
            }

            // Resize webview to full content height
            let fullFrame = NSRect(x: 0, y: 0, width: max(size.width, 1440), height: size.height)
            webView.frame = fullFrame

            // Wait for re-layout then snapshot
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                let snapshotConfig = WKSnapshotConfiguration()
                snapshotConfig.rect = NSRect(origin: .zero, size: fullFrame.size)

                webView.takeSnapshot(with: snapshotConfig) { [weak self] image, error in
                    if let error {
                        self?.completionHandler?(.failure(error))
                        return
                    }
                    guard let image else {
                        self?.completionHandler?(.failure(CaptureError.scrollCaptureFailed("Snapshot returned nil")))
                        return
                    }

                    // Convert NSImage to CGImage
                    guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                        self?.completionHandler?(.failure(CaptureError.scrollCaptureFailed("Failed to convert to CGImage")))
                        return
                    }

                    self?.completionHandler?(.success(cgImage))
                    self?.cleanup()
                }
            }
        }
    }

    private func cleanup() {
        webView = nil
        completionHandler = nil
    }
}

// MARK: - WKNavigationDelegate

extension ScrollCapture: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Wait for page to fully render
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.captureFullContent()
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        completionHandler?(.failure(error))
        cleanup()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        completionHandler?(.failure(error))
        cleanup()
    }
}

// MARK: - Content Size

private struct ContentSize: Decodable {
    let width: CGFloat
    let height: CGFloat
}
