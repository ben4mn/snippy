import AVFoundation
import CoreMedia

/// Handles mixing system audio (from ScreenCaptureKit) with microphone input
final class AudioMixer {
    private var micCaptureSession: AVCaptureSession?
    private var micOutput: AVCaptureAudioDataOutput?
    private var micBufferHandler: ((CMSampleBuffer) -> Void)?

    private let micQueue = DispatchQueue(label: "com.snippy.mic", qos: .userInteractive)

    // MARK: - Microphone Capture

    func startMicrophoneCapture(bufferHandler: @escaping (CMSampleBuffer) -> Void) throws {
        guard let mic = AVCaptureDevice.default(for: .audio) else {
            throw CaptureError.videoRecordingFailed("No microphone found")
        }

        let session = AVCaptureSession()
        session.beginConfiguration()

        let input = try AVCaptureDeviceInput(device: mic)
        guard session.canAddInput(input) else {
            throw CaptureError.videoRecordingFailed("Cannot add microphone input")
        }
        session.addInput(input)

        let output = AVCaptureAudioDataOutput()
        let delegate = MicOutputDelegate(handler: bufferHandler)
        output.setSampleBufferDelegate(delegate, queue: micQueue)

        guard session.canAddOutput(output) else {
            throw CaptureError.videoRecordingFailed("Cannot add microphone output")
        }
        session.addOutput(output)

        session.commitConfiguration()
        session.startRunning()

        self.micCaptureSession = session
        self.micOutput = output
        self.micBufferHandler = bufferHandler
    }

    func stopMicrophoneCapture() {
        micCaptureSession?.stopRunning()
        micCaptureSession = nil
        micOutput = nil
        micBufferHandler = nil
    }
}

// MARK: - Mic Output Delegate

private class MicOutputDelegate: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate {
    let handler: (CMSampleBuffer) -> Void

    init(handler: @escaping (CMSampleBuffer) -> Void) {
        self.handler = handler
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        handler(sampleBuffer)
    }
}
