import AppKit
import CoreGraphics

enum EditorRenderer {
    static func render(document: EditorDocument) -> CGImage? {
        guard let baseImage = NSImage(data: document.baseImagePNGData)?
            .cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        let width = Int(document.canvasSize.width)
        let height = Int(document.canvasSize.height)
        guard width > 0, height > 0 else { return nil }

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .high
        context.draw(baseImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        for layer in document.layers.sorted(by: { $0.zIndex < $1.zIndex }) {
            draw(layer: layer, in: context, canvasHeight: CGFloat(height))
        }

        return context.makeImage()
    }

    private static func draw(layer: AnyCanvasLayer, in context: CGContext, canvasHeight: CGFloat) {
        switch layer {
        case .shape(let shape):
            let rect = flipped(rect: shape.frame, canvasHeight: canvasHeight)
            context.setAlpha(CGFloat(shape.style.opacity))
            context.setLineWidth(shape.style.lineWidth)
            context.setStrokeColor(shape.style.strokeHex.cgColor)
            context.setFillColor(shape.style.fillHex.cgColor)
            switch shape.kind {
            case .rectangle:
                context.fill(rect)
                context.stroke(rect)
            case .roundedRectangle:
                let path = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
                context.addPath(path)
                context.drawPath(using: .fillStroke)
            case .ellipse:
                context.fillEllipse(in: rect)
                context.strokeEllipse(in: rect)
            }

        case .text(let textLayer):
            drawText(
                textLayer.text,
                frame: flipped(rect: textLayer.frame, canvasHeight: canvasHeight),
                style: textLayer.style,
                in: context
            )

        case .callout(let callout):
            let rect = flipped(rect: callout.frame, canvasHeight: canvasHeight)
            let path = CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil)
            context.setFillColor(callout.style.fillHex.cgColor)
            context.setStrokeColor(callout.style.strokeHex.cgColor)
            context.setLineWidth(callout.style.lineWidth)
            context.addPath(path)
            context.drawPath(using: .fillStroke)
            drawText(callout.text, frame: rect.insetBy(dx: 8, dy: 8), style: callout.style, in: context)

        case .blur(let blur):
            let rect = flipped(rect: blur.frame, canvasHeight: canvasHeight)
            // Use opaque fill for reliable redaction in export.
            context.setFillColor(NSColor.black.withAlphaComponent(0.92).cgColor)
            context.fill(rect)

        case .step(let step):
            let rect = flipped(rect: step.frame, canvasHeight: canvasHeight)
            context.setFillColor(step.style.strokeHex.cgColor)
            context.fillEllipse(in: rect)
            drawText(
                "\(step.stepNumber)",
                frame: rect,
                style: LayerStyle(
                    strokeHex: "#FFFFFF",
                    fillHex: "#00000000",
                    lineWidth: 1,
                    opacity: 1,
                    fontSize: max(step.style.fontSize, 14)
                ),
                in: context,
                centered: true
            )

        case .image(let image):
            guard let nsImage = NSImage(data: image.imagePNGData),
                  let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
            context.setAlpha(CGFloat(image.style.opacity))
            context.draw(cgImage, in: flipped(rect: image.frame, canvasHeight: canvasHeight))

        case .arrow(let arrow):
            let rect = flipped(rect: arrow.frame, canvasHeight: canvasHeight)
            let start = CGPoint(x: rect.minX, y: rect.minY)
            let end = CGPoint(x: rect.maxX, y: rect.maxY)
            context.setStrokeColor(arrow.style.strokeHex.cgColor)
            context.setLineWidth(max(arrow.style.lineWidth, 2))
            context.setLineCap(.round)
            context.move(to: start)
            context.addLine(to: end)
            context.strokePath()
            drawArrowHead(from: start, to: end, color: arrow.style.strokeHex.cgColor, in: context)

        case .highlight(let highlight):
            let rect = flipped(rect: highlight.frame, canvasHeight: canvasHeight)
            context.setFillColor(NSColor.systemYellow.withAlphaComponent(0.35).cgColor)
            context.fill(rect)
        }
    }

    private static func drawArrowHead(from start: CGPoint, to end: CGPoint, color: CGColor, in context: CGContext) {
        let angle = atan2(end.y - start.y, end.x - start.x)
        let size: CGFloat = 12
        let left = CGPoint(
            x: end.x - size * cos(angle - .pi / 6),
            y: end.y - size * sin(angle - .pi / 6)
        )
        let right = CGPoint(
            x: end.x - size * cos(angle + .pi / 6),
            y: end.y - size * sin(angle + .pi / 6)
        )
        context.setFillColor(color)
        context.beginPath()
        context.move(to: end)
        context.addLine(to: left)
        context.addLine(to: right)
        context.closePath()
        context.fillPath()
    }

    private static func drawText(
        _ text: String,
        frame: CGRect,
        style: LayerStyle,
        in context: CGContext,
        centered: Bool = false
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = centered ? .center : .left

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: style.fontSize, weight: .semibold),
            .foregroundColor: NSColor(cgColor: style.strokeHex.cgColor) ?? .white,
            .paragraphStyle: paragraph
        ]

        let attr = NSAttributedString(string: text, attributes: attributes)
        let graphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphicsContext
        attr.draw(in: frame)
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func flipped(rect: CGRect, canvasHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.minX,
            y: canvasHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }
}

extension String {
    var cgColor: CGColor {
        NSColor(hex: self).cgColor
    }
}

extension NSColor {
    convenience init(hex: String) {
        let trimmed = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: trimmed).scanHexInt64(&int)

        let r, g, b, a: UInt64
        switch trimmed.count {
        case 8:
            r = int >> 24
            g = (int >> 16) & 0xFF
            b = (int >> 8) & 0xFF
            a = int & 0xFF
        case 6:
            r = int >> 16
            g = (int >> 8) & 0xFF
            b = int & 0xFF
            a = 0xFF
        default:
            r = 255; g = 59; b = 48; a = 255
        }

        self.init(
            red: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: CGFloat(a) / 255
        )
    }
}
