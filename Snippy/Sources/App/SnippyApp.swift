import SwiftUI
import Combine

@main
struct SnippyApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var hotkeyManager = HotkeyManager()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(appState)
                .onAppear {
                    AppStateHolder.shared = appState
                    hotkeyManager.retrySetupIfNeeded()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    hotkeyManager.retrySetupIfNeeded()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    Task { await appState.stopRecordingForQuit() }
                }
        } label: {
            Image(systemName: appState.isRecording ? "record.circle.fill" : "scissors")
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(appState.isRecording ? .red : .primary)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(appState)
        }
    }
}
