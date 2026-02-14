import AppKit
import Foundation

struct ShareResult: Identifiable {
    let id = UUID()
    let destinationID: String
    let destinationName: String
    let status: ShareStatus
    let message: String
    let url: URL?
    let timestamp: Date
}

enum ShareStatus {
    case success
    case failed
}

protocol ShareDestination {
    var id: String { get }
    var displayName: String { get }
    @MainActor
    func share(record: CaptureRecord) async -> ShareResult
}

@MainActor
final class ShareManager: ObservableObject {
    static let shared = ShareManager()

    @Published private(set) var lastResult: ShareResult?
    @Published var webhookURLString: String = ""
    @Published private(set) var lastAttemptCount: Int = 0

    let destinations: [ShareDestination]
    private let retryDelayNanoseconds: UInt64

    init(
        destinations: [ShareDestination]? = nil,
        retryDelayNanoseconds: UInt64 = 300_000_000
    ) {
        self.destinations = destinations ?? [
            ClipboardShareDestination(),
            RevealInFinderShareDestination(),
            MailDraftShareDestination(),
            WebhookShareDestination(),
            LocalLinkShareDestination()
        ]
        self.retryDelayNanoseconds = retryDelayNanoseconds
    }

    func share(record: CaptureRecord, destinationID: String, maxAttempts: Int = 2) async {
        guard let destination = destinations.first(where: { $0.id == destinationID }) else { return }
        var attempts = 0
        let effectiveMaxAttempts = max(1, maxAttempts)
        var result = ShareResult(
            destinationID: destination.id,
            destinationName: destination.displayName,
            status: .failed,
            message: "Share not started",
            url: nil,
            timestamp: Date()
        )

        while attempts < effectiveMaxAttempts {
            attempts += 1
            result = await destination.share(record: record)
            if result.status == .success {
                break
            }
            if attempts < effectiveMaxAttempts {
                try? await Task.sleep(nanoseconds: retryDelayNanoseconds)
            }
        }

        lastAttemptCount = attempts
        if result.status == .failed, attempts > 1 {
            let retryLabel = "after \(attempts) attempts"
            result = ShareResult(
                destinationID: result.destinationID,
                destinationName: result.destinationName,
                status: result.status,
                message: "\(result.message) (\(retryLabel))",
                url: result.url,
                timestamp: Date()
            )
        }
        lastResult = result
    }
}

struct ClipboardShareDestination: ShareDestination {
    let id = "clipboard"
    let displayName = "Clipboard"

    func share(record: CaptureRecord) async -> ShareResult {
        guard let fileURL = record.resolvedFileURL else {
            return ShareResult(destinationID: id, destinationName: displayName, status: .failed, message: "No file to share", url: nil, timestamp: Date())
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([fileURL as NSURL, fileURL.path as NSString])
        return ShareResult(destinationID: id, destinationName: displayName, status: .success, message: "Copied file URL to clipboard", url: fileURL, timestamp: Date())
    }
}

struct RevealInFinderShareDestination: ShareDestination {
    let id = "finder"
    let displayName = "Reveal in Finder"

    func share(record: CaptureRecord) async -> ShareResult {
        guard let fileURL = record.resolvedFileURL else {
            return ShareResult(destinationID: id, destinationName: displayName, status: .failed, message: "No file to reveal", url: nil, timestamp: Date())
        }
        NSWorkspace.shared.activateFileViewerSelecting([fileURL])
        return ShareResult(destinationID: id, destinationName: displayName, status: .success, message: "Opened in Finder", url: fileURL, timestamp: Date())
    }
}

struct MailDraftShareDestination: ShareDestination {
    let id = "mail"
    let displayName = "Email Draft"

    func share(record: CaptureRecord) async -> ShareResult {
        let body = "Snippy capture: \(record.resolvedFileURL?.absoluteString ?? "No file path")"
        let encodedBody = body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? body
        let url = URL(string: "mailto:?subject=Snippy%20Capture&body=\(encodedBody)")!
        NSWorkspace.shared.open(url)
        return ShareResult(destinationID: id, destinationName: displayName, status: .success, message: "Opened email draft", url: nil, timestamp: Date())
    }
}

struct WebhookShareDestination: ShareDestination {
    let id = "webhook"
    let displayName = "Webhook"

    func share(record: CaptureRecord) async -> ShareResult {
        let urlString = UserDefaults.standard.string(forKey: "snippy.share.webhookURL") ?? ""
        guard let url = URL(string: urlString), !urlString.isEmpty else {
            return ShareResult(destinationID: id, destinationName: displayName, status: .failed, message: "Set webhook URL in settings first", url: nil, timestamp: Date())
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "id": record.id.uuidString,
            "mode": record.modeRawValue,
            "filePath": record.filePath ?? "",
            "fileURL": record.resolvedFileURL?.absoluteString ?? "",
            "createdAt": ISO8601DateFormatter().string(from: record.createdAt)
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            if (200...299).contains(statusCode) {
                return ShareResult(destinationID: id, destinationName: displayName, status: .success, message: "Webhook delivered", url: url, timestamp: Date())
            }
            return ShareResult(destinationID: id, destinationName: displayName, status: .failed, message: "Webhook status \(statusCode)", url: url, timestamp: Date())
        } catch {
            return ShareResult(destinationID: id, destinationName: displayName, status: .failed, message: error.localizedDescription, url: url, timestamp: Date())
        }
    }
}

struct LocalLinkShareDestination: ShareDestination {
    let id = "local-link"
    let displayName = "Copy Share Link"

    func share(record: CaptureRecord) async -> ShareResult {
        guard let fileURL = record.resolvedFileURL else {
            return ShareResult(destinationID: id, destinationName: displayName, status: .failed, message: "No file path", url: nil, timestamp: Date())
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(fileURL.absoluteString, forType: .string)
        return ShareResult(destinationID: id, destinationName: displayName, status: .success, message: "Copied local share link", url: fileURL, timestamp: Date())
    }
}

private extension CaptureRecord {
    var resolvedFileURL: URL? {
        guard let filePath, !filePath.isEmpty else { return nil }
        return URL(fileURLWithPath: filePath)
    }
}
