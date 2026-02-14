import AppKit

enum FileManagerHelpers {
    /// Generate a timestamped output URL
    static func generateOutputURL(directory: URL, extension ext: String) -> URL {
        // Ensure directory exists
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = formatter.string(from: Date())
        let filename = "Snippy_\(timestamp).\(ext)"

        return directory.appendingPathComponent(filename)
    }

    /// Get the default output directory
    static var defaultOutputDirectory: URL {
        let picturesDir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first!
        return picturesDir.appendingPathComponent("Snippy")
    }

    /// Open a file in Finder
    static func revealInFinder(_ url: URL) {
        NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: url.deletingLastPathComponent().path)
    }

    /// Open a file with the default application
    static func openFile(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    /// Get the size of a file in a human-readable format
    static func fileSize(at url: URL) -> String? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? Int64 else {
            return nil
        }

        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}
