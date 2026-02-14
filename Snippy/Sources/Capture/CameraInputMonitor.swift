@preconcurrency import AVFoundation
import Foundation

struct CameraInputDevice: Identifiable, Hashable {
    let id: String
    let name: String
}

@MainActor
final class CameraInputMonitor: ObservableObject {
    @Published private(set) var devices: [CameraInputDevice] = []

    init() {
        refreshDevices()
    }

    func refreshDevices() {
        let inputs = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external],
            mediaType: .video,
            position: .unspecified
        ).devices
        devices = inputs
            .map { CameraInputDevice(id: $0.uniqueID, name: $0.localizedName) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
