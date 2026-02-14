import AVFoundation
import Foundation

struct AudioInputDevice: Identifiable, Hashable {
    let id: String
    let name: String
}

@MainActor
final class AudioInputMonitor: NSObject, ObservableObject {
    @Published private(set) var devices: [AudioInputDevice] = []
    @Published private(set) var level: Float = 0
    @Published private(set) var isMonitoring = false

    private var session: AVCaptureSession?
    private var output: AVCaptureAudioDataOutput?
    private let queue = DispatchQueue(label: "com.snippy.audio-input-monitor")

    override init() {
        super.init()
        refreshDevices()
    }

    func refreshDevices() {
        let inputs = AVCaptureDevice.devices(for: .audio)
        devices = inputs.map { AudioInputDevice(id: $0.uniqueID, name: $0.localizedName) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func startMonitoring(deviceID: String?) {
        stopMonitoring()
        refreshDevices()

        guard Permissions.microphonePermissionStatus() == .authorized else { return }
        guard let device = resolvedDevice(deviceID: deviceID) else { return }

        do {
            let session = AVCaptureSession()
            session.beginConfiguration()

            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
            }

            let output = AVCaptureAudioDataOutput()
            if session.canAddOutput(output) {
                session.addOutput(output)
            }
            output.setSampleBufferDelegate(self, queue: queue)

            session.commitConfiguration()
            session.startRunning()

            self.session = session
            self.output = output
            self.isMonitoring = true
        } catch {
            print("Audio monitor failed: \(error)")
            stopMonitoring()
        }
    }

    func stopMonitoring() {
        if let session {
            session.stopRunning()
        }
        session = nil
        output = nil
        isMonitoring = false
        level = 0
    }

    private func resolvedDevice(deviceID: String?) -> AVCaptureDevice? {
        if let deviceID, !deviceID.isEmpty,
           let selected = AVCaptureDevice.devices(for: .audio).first(where: { $0.uniqueID == deviceID }) {
            return selected
        }
        return AVCaptureDevice.default(for: .audio)
    }
}

extension AudioInputMonitor: AVCaptureAudioDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let channelPower = connection.audioChannels.first?.averagePowerLevel ?? -120
        // Convert dBFS to a 0...1 meter value.
        let linear = max(0, min(1, pow(10, channelPower / 20)))
        Task { @MainActor [weak self] in
            guard let self else { return }
            level = (level * 0.65) + (linear * 0.35)
        }
    }
}
