import AppKit
import ImageIO
import UniformTypeIdentifiers

enum ImageProcessor {

    /// Save a CGImage to disk in the specified format
    static func save(
        _ image: CGImage,
        to url: URL,
        format: ImageFormat,
        jpegQuality: Double = 0.9
    ) {
        // Ensure directory exists
        let directory = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            typeIdentifier(for: format) as CFString,
            1,
            nil
        ) else {
            print("Failed to create image destination at \(url)")
            return
        }

        var properties: [CFString: Any] = [:]
        if format == .jpg {
            properties[kCGImageDestinationLossyCompressionQuality] = jpegQuality
        }

        CGImageDestinationAddImage(destination, image, properties as CFDictionary)

        if !CGImageDestinationFinalize(destination) {
            print("Failed to write image to \(url)")
        }
    }

    /// Convert CGImage to NSImage
    static func toNSImage(_ cgImage: CGImage) -> NSImage {
        NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    /// Resize a CGImage
    static func resize(_ image: CGImage, maxDimension: Int) -> CGImage? {
        let width = image.width
        let height = image.height

        guard width > maxDimension || height > maxDimension else { return image }

        let scale: CGFloat
        if width > height {
            scale = CGFloat(maxDimension) / CGFloat(width)
        } else {
            scale = CGFloat(maxDimension) / CGFloat(height)
        }

        let newWidth = Int(CGFloat(width) * scale)
        let newHeight = Int(CGFloat(height) * scale)

        guard let context = CGContext(
            data: nil,
            width: newWidth,
            height: newHeight,
            bitsPerComponent: image.bitsPerComponent,
            bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: image.bitmapInfo.rawValue
        ) else { return nil }

        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: newWidth, height: newHeight))

        return context.makeImage()
    }

    /// Create animated GIF from frames
    static func createGIF(
        from frames: [CGImage],
        frameDelay: Double = 0.1,
        outputURL: URL
    ) -> Bool {
        guard let destination = CGImageDestinationCreateWithURL(
            outputURL as CFURL,
            UTType.gif.identifier as CFString,
            frames.count,
            nil
        ) else { return false }

        let gifProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [
                kCGImagePropertyGIFLoopCount: 0 // Loop forever
            ]
        ]
        CGImageDestinationSetProperties(destination, gifProperties as CFDictionary)

        let frameProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [
                kCGImagePropertyGIFDelayTime: frameDelay
            ]
        ]

        for frame in frames {
            CGImageDestinationAddImage(destination, frame, frameProperties as CFDictionary)
        }

        return CGImageDestinationFinalize(destination)
    }

    // MARK: - Private

    private static func typeIdentifier(for format: ImageFormat) -> String {
        switch format {
        case .png: return UTType.png.identifier
        case .jpg: return UTType.jpeg.identifier
        }
    }
}
