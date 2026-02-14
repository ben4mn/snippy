import CoreGraphics
import Foundation

enum SensitiveDataDetector {
    private static let patterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: #"\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b"#, options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: #"\b(?:\+?1[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}\b"#, options: []),
        try! NSRegularExpression(pattern: #"\b(?:\d[ -]*?){13,19}\b"#, options: [])
    ]

    static func detectSensitiveRegions(in image: CGImage, ocrEngine: OCREngine) -> [CGRect] {
        guard let observations = try? ocrEngine.recognizeTextWithBounds(in: image) else {
            return []
        }

        let width = CGFloat(image.width)
        let height = CGFloat(image.height)

        var regions: [CGRect] = []
        for observation in observations {
            if containsSensitivePattern(observation.text) {
                let normalized = observation.bounds
                // Vision bounds are normalized with origin at bottom-left.
                let rect = CGRect(
                    x: normalized.minX * width,
                    y: (1 - normalized.maxY) * height,
                    width: normalized.width * width,
                    height: normalized.height * height
                ).insetBy(dx: -6, dy: -4)
                regions.append(rect)
            }
        }
        return regions
    }

    static func containsSensitivePattern(_ text: String) -> Bool {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return patterns.contains { regex in
            regex.firstMatch(in: text, options: [], range: range) != nil
        }
    }
}
