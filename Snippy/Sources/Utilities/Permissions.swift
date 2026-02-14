import ScreenCaptureKit
import AVFoundation
import AppKit

@MainActor
enum Permissions {
    enum ScreenRecordingAccessState {
        case granted
        case denied
        case grantedRequiresRestart
    }

    private static var lastScreenRequestDate: Date?
    private static var cachedScreenRequestState: ScreenRecordingAccessState?
    private static let screenRequestDebounceSeconds: TimeInterval = 1.2

    /// Check if screen recording permission is currently available to this process.
    static func hasScreenRecordingPermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Request screen recording permission and return a concrete state.
    static func requestScreenRecordingPermission() -> ScreenRecordingAccessState {
        if let lastScreenRequestDate,
           let cachedScreenRequestState,
           Date().timeIntervalSince(lastScreenRequestDate) < screenRequestDebounceSeconds {
            return cachedScreenRequestState
        }

        let state: ScreenRecordingAccessState
        if hasScreenRecordingPermission() {
            state = .granted
        } else {
            let granted = CGRequestScreenCaptureAccess()
            if !granted {
                state = .denied
            } else {
                // macOS may require relaunch before APIs can use newly granted permission.
                state = hasScreenRecordingPermission() ? .granted : .grantedRequiresRestart
            }
        }

        lastScreenRequestDate = Date()
        cachedScreenRequestState = state
        return state
    }

    /// Check microphone permission status
    static func microphonePermissionStatus() -> AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    /// Request microphone permission
    static func requestMicrophonePermission() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    /// Check camera permission status
    static func cameraPermissionStatus() -> AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    /// Request camera permission
    static func requestCameraPermission() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }

    /// Check accessibility permission (needed for global hotkeys via CGEvent tap)
    static func hasAccessibilityPermission() -> Bool {
        AXIsProcessTrusted()
    }

    /// Request accessibility permission (opens System Settings)
    static func requestAccessibilityPermission() {
        let options = [
            "AXTrustedCheckOptionPrompt": true
        ] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    /// Check all required permissions and return which are missing
    static func checkAllPermissions() -> [PermissionType] {
        var missing: [PermissionType] = []

        if !hasScreenRecordingPermission() {
            missing.append(.screenRecording)
        }
        if !hasAccessibilityPermission() {
            missing.append(.accessibility)
        }
        // Microphone is optional, only check if explicitly needed
        return missing
    }

    /// Open System Settings to the privacy pane
    static func openPrivacySettings(for type: PermissionType) {
        let urlString: String
        switch type {
        case .screenRecording:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        case .accessibility:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case .microphone:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
        case .camera:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
        case .automation:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
        }

        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}

enum PermissionType: String, CaseIterable {
    case screenRecording = "Screen Recording"
    case accessibility = "Accessibility"
    case microphone = "Microphone"
    case camera = "Camera"
    case automation = "Automation"

    var description: String {
        switch self {
        case .screenRecording: return "Required for capturing screenshots and video"
        case .accessibility: return "Required for global keyboard shortcuts"
        case .microphone: return "Required for recording microphone audio"
        case .camera: return "Required for webcam overlay"
        case .automation: return "Required for browser URL access for scrolling capture"
        }
    }
}
