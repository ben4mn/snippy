import AppKit
@preconcurrency import AVFoundation

@MainActor
final class RecordingWebcamOverlay {
    private static var panel: NSPanel?
    private static var previewView: WebcamPreviewView?

    static func show(
        in region: CGRect,
        deviceID: String?,
        position: RecordingOverlayPosition,
        sizePreset: RecordingOverlaySizePreset,
        shape: RecordingOverlayShape
    ) {
        hide()

        let frame = overlayFrame(in: region, position: position, sizePreset: sizePreset)
        guard frame.width > 10, frame.height > 10 else { return }

        let window = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.level = .statusBar
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.isReleasedWhenClosed = false

        let preview = WebcamPreviewView(frame: NSRect(origin: .zero, size: frame.size), deviceID: deviceID)
        preview.applyShape(shape)
        window.contentView = preview
        window.orderFrontRegardless()

        panel = window
        previewView = preview
    }

    static func hide() {
        previewView?.stop()
        previewView = nil
        panel?.close()
        panel = nil
    }

    private static func overlayFrame(
        in region: CGRect,
        position: RecordingOverlayPosition,
        sizePreset: RecordingOverlaySizePreset
    ) -> CGRect {
        let margin: CGFloat = 14
        let width = max(160, region.width * sizePreset.widthRatio)
        let height = width * 9.0 / 16.0

        let x: CGFloat
        switch position {
        case .topLeft, .bottomLeft:
            x = region.minX + margin
        case .topRight, .bottomRight:
            x = region.maxX - width - margin
        }

        let y: CGFloat
        switch position {
        case .topLeft, .topRight:
            y = region.maxY - height - margin
        case .bottomLeft, .bottomRight:
            y = region.minY + margin
        }

        return CGRect(x: x, y: y, width: width, height: height)
    }
}

private final class WebcamPreviewView: NSView {
    private let previewLayer = AVCaptureVideoPreviewLayer()
    private let sessionQueue = DispatchQueue(label: "com.snippy.webcam-overlay")
    private var session: AVCaptureSession?

    init(frame frameRect: NSRect, deviceID: String?) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.5).cgColor

        previewLayer.videoGravity = .resizeAspectFill
        layer?.addSublayer(previewLayer)

        configureSession(deviceID: deviceID)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        previewLayer.frame = bounds
    }

    func applyShape(_ shape: RecordingOverlayShape) {
        switch shape {
        case .roundedRect:
            layer?.cornerRadius = 14
        case .circle:
            layer?.cornerRadius = min(bounds.width, bounds.height) / 2
        }
        layer?.masksToBounds = true
        needsLayout = true
    }

    func stop() {
        if let session {
            sessionQueue.async {
                if session.isRunning {
                    session.stopRunning()
                }
            }
        }
        previewLayer.session = nil
        session = nil
    }

    private func configureSession(deviceID: String?) {
        guard Permissions.cameraPermissionStatus() == .authorized else { return }

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external],
            mediaType: .video,
            position: .unspecified
        )

        let selectedDevice: AVCaptureDevice?
        if let deviceID,
           !deviceID.isEmpty,
           let matched = discovery.devices.first(where: { $0.uniqueID == deviceID }) {
            selectedDevice = matched
        } else {
            selectedDevice = discovery.devices.first
        }

        guard let selectedDevice else { return }

        do {
            let session = AVCaptureSession()
            session.beginConfiguration()
            session.sessionPreset = .high

            let input = try AVCaptureDeviceInput(device: selectedDevice)
            if session.canAddInput(input) {
                session.addInput(input)
            }

            session.commitConfiguration()
            previewLayer.session = session
            self.session = session

            sessionQueue.async {
                session.startRunning()
            }
        } catch {
            print("Failed to configure webcam overlay: \(error)")
            stop()
        }
    }
}
