@preconcurrency import ScreenCaptureKit
import AVFoundation
import CoreMedia

@MainActor
final class VideoRecorder: NSObject, ObservableObject {
    private var stream: SCStream?
    private var outputURL: URL?
    private var recordingOutputObject: NSObject?
    private var pendingStopContinuation: CheckedContinuation<URL, Error>?
    private var isStopping = false

    var onStreamStopped: ((Error?) -> Void)?
    var currentOutputURL: URL? { outputURL }

    var hasActiveCapture: Bool {
        stream != nil
    }

    // MARK: - Start Recording

    func startRecording(
        window: SCWindow? = nil,
        region: CGRect?,
        outputURL: URL,
        frameRate: Int,
        codec: VideoCodec,
        includeCursor: Bool,
        captureAudio: Bool,
        captureMicrophone: Bool,
        microphoneDeviceID: String?
    ) async throws {
        guard #available(macOS 15.0, *) else {
            throw CaptureError.videoRecordingFailed("Video recording requires macOS 15 or newer")
        }

        self.outputURL = outputURL
        pendingStopContinuation = nil
        isStopping = false

        do {
            let filter: SCContentFilter
            let config = SCStreamConfiguration()

            if let window {
                filter = SCContentFilter(desktopIndependentWindow: window)

                let pxScale = max(CGFloat(filter.pointPixelScale), 1.0)
                let width = Int(filter.contentRect.width * pxScale)
                let height = Int(filter.contentRect.height * pxScale)
                config.width = max(width & ~1, 2)
                config.height = max(height & ~1, 2)
            } else {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first else {
                    throw CaptureError.noDisplayFound
                }

                filter = SCContentFilter(display: display, excludingWindows: [])
                if let region {
                    config.sourceRect = region
                    config.width = max(Int(region.width) & ~1, 2)
                    config.height = max(Int(region.height) & ~1, 2)
                } else {
                    config.width = display.width
                    config.height = display.height
                }
            }

            config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(frameRate))
            config.showsCursor = includeCursor
            config.pixelFormat = kCVPixelFormatType_32BGRA
            config.queueDepth = 8
            config.capturesAudio = captureAudio
            config.captureMicrophone = captureMicrophone
            if captureMicrophone,
               let microphoneDeviceID,
               !microphoneDeviceID.isEmpty {
                config.microphoneCaptureDeviceID = microphoneDeviceID
            }
            config.sampleRate = 48_000
            config.channelCount = 2

            NSLog(
                "[Snippy] Config: %dx%d window=%@ region=%@",
                config.width,
                config.height,
                String(describing: window?.windowID),
                String(describing: region)
            )

            try? FileManager.default.removeItem(at: outputURL)

            let recordingConfig = SCRecordingOutputConfiguration()
            recordingConfig.outputURL = outputURL

            let preferredCodec: AVVideoCodecType = codec == .h265 ? .hevc : .h264
            if recordingConfig.availableVideoCodecTypes.contains(preferredCodec) {
                recordingConfig.videoCodecType = preferredCodec
            }

            if recordingConfig.availableOutputFileTypes.contains(.mp4) {
                recordingConfig.outputFileType = .mp4
            }

            let recordingOutput = SCRecordingOutput(configuration: recordingConfig, delegate: self)
            let stream = SCStream(filter: filter, configuration: config, delegate: self)

            try stream.addRecordingOutput(recordingOutput)

            try await stream.startCapture()
            self.stream = stream
            self.recordingOutputObject = recordingOutput
            NSLog("[Snippy] Stream capture started")
        } catch {
            await abortRecordingIfNeeded()
            throw error
        }
    }

    // MARK: - Stop Recording

    func stopRecording() async throws -> URL {
        guard let stream, let url = outputURL else {
            throw CaptureError.videoRecordingFailed("No active recording")
        }

        isStopping = true

        return try await withCheckedThrowingContinuation { continuation in
            pendingStopContinuation = continuation

            Task { @MainActor [weak self] in
                guard let self else { return }

                do {
                    try await stream.stopCapture()
                } catch {
                    self.resumeStopContinuation(throwing: error)
                    return
                }

                // Fallback in case recording delegate callback is delayed/missed.
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    guard let self, self.pendingStopContinuation != nil else { return }

                    if FileManager.default.fileExists(atPath: url.path) {
                        self.resumeStopContinuation(with: url)
                    } else {
                        self.resumeStopContinuation(
                            throwing: CaptureError.videoRecordingFailed("Recording stopped but output file was not created")
                        )
                    }
                }
            }
        }
    }

    // MARK: - Cleanup

    func abortRecordingIfNeeded() async {
        if let stream {
            try? await stream.stopCapture()
        }
        resumeStopContinuation(throwing: CaptureError.videoRecordingFailed("Recording aborted"))
        cleanupAfterStop()
    }

    private func cleanupAfterStop() {
        stream = nil
        recordingOutputObject = nil
        outputURL = nil
        isStopping = false
    }

    private func resumeStopContinuation(with url: URL) {
        guard let continuation = pendingStopContinuation else { return }
        pendingStopContinuation = nil
        cleanupAfterStop()
        continuation.resume(returning: url)
    }

    private func resumeStopContinuation(throwing error: Error) {
        guard let continuation = pendingStopContinuation else { return }
        pendingStopContinuation = nil
        cleanupAfterStop()
        continuation.resume(throwing: error)
    }
}

// MARK: - SCStreamDelegate

extension VideoRecorder: SCStreamDelegate {
    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        NSLog("[Snippy] Stream error: %@", error.localizedDescription)
        Task { @MainActor [weak self] in
            guard let self else { return }

            if self.pendingStopContinuation != nil {
                self.resumeStopContinuation(throwing: error)
            } else {
                let wasStopping = self.isStopping
                self.cleanupAfterStop()
                if !wasStopping {
                    self.onStreamStopped?(error)
                }
            }
        }
    }
}

// MARK: - SCRecordingOutputDelegate

@available(macOS 15.0, *)
extension VideoRecorder: SCRecordingOutputDelegate {
    nonisolated func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        NSLog("[Snippy] Recording started")
    }

    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: any Error) {
        NSLog("[Snippy] Recording failed: %@", error.localizedDescription)
        Task { @MainActor [weak self] in
            guard let self else { return }

            if self.pendingStopContinuation != nil {
                self.resumeStopContinuation(throwing: error)
            } else {
                self.cleanupAfterStop()
                self.onStreamStopped?(error)
            }
        }
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor [weak self] in
            guard let self, let url = self.outputURL else { return }
            self.resumeStopContinuation(with: url)
            NSLog("[Snippy] Recording saved: %@", url.path)
        }
    }
}
