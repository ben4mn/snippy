@preconcurrency import AVFoundation
import Foundation

@MainActor
final class WebcamRecorder: NSObject {
    private var session: AVCaptureSession?
    private var output: AVCaptureMovieFileOutput?
    private var currentOutputURL: URL?
    private var pendingStopContinuation: CheckedContinuation<URL, Error>?

    var isRecording: Bool {
        output?.isRecording == true
    }

    func startRecording(deviceID: String?, outputURL: URL) throws {
        guard !isRecording else { return }

        try? FileManager.default.removeItem(at: outputURL)
        let session = AVCaptureSession()
        session.beginConfiguration()
        session.sessionPreset = .high

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external],
            mediaType: .video,
            position: .unspecified
        )
        let selectedDevice: AVCaptureDevice?
        if let deviceID, !deviceID.isEmpty {
            selectedDevice = discovery.devices.first(where: { $0.uniqueID == deviceID })
        } else {
            selectedDevice = discovery.devices.first
        }
        guard let selectedDevice else {
            throw CaptureError.videoRecordingFailed("No webcam device found")
        }

        let input = try AVCaptureDeviceInput(device: selectedDevice)
        guard session.canAddInput(input) else {
            throw CaptureError.videoRecordingFailed("Could not attach webcam input")
        }
        session.addInput(input)

        let output = AVCaptureMovieFileOutput()
        guard session.canAddOutput(output) else {
            throw CaptureError.videoRecordingFailed("Could not create webcam recorder output")
        }
        session.addOutput(output)

        session.commitConfiguration()
        session.startRunning()

        self.session = session
        self.output = output
        currentOutputURL = outputURL
        output.startRecording(to: outputURL, recordingDelegate: self)
    }

    func stopRecording() async throws -> URL {
        guard let output, output.isRecording else {
            throw CaptureError.videoRecordingFailed("No active webcam recording")
        }

        return try await withCheckedThrowingContinuation { continuation in
            pendingStopContinuation = continuation
            output.stopRecording()
        }
    }

    func abortRecordingIfNeeded() {
        if let output, output.isRecording {
            output.stopRecording()
        }
        cleanup()
    }

    private func cleanup() {
        pendingStopContinuation = nil
        output = nil
        if let session {
            session.stopRunning()
        }
        session = nil
        currentOutputURL = nil
    }
}

extension WebcamRecorder: AVCaptureFileOutputRecordingDelegate {
    nonisolated func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.cleanup() }

            if let error {
                self.pendingStopContinuation?.resume(throwing: error)
                self.pendingStopContinuation = nil
                return
            }

            if let continuation = self.pendingStopContinuation {
                self.pendingStopContinuation = nil
                continuation.resume(returning: outputFileURL)
            }
        }
    }
}
