import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.openSettings) private var openSettings
    @ObservedObject private var presetStore = CapturePresetStore.shared
    @ObservedObject private var libraryStore = CaptureLibraryStore.shared
    @ObservedObject private var shareManager = ShareManager.shared

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "scissors")
                    .font(.title3)
                Text("Snippy")
                    .font(.headline)
                Spacer()
                Button {
                    showSettingsWindow()
                } label: {
                    Image(systemName: "gear")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // Capture Actions
            VStack(spacing: 2) {
                ForEach(presetStore.presets) { preset in
                    CaptureButton(
                        title: preset.name,
                        icon: iconForPreset(preset.mode),
                        shortcut: preset.hotkey.displayString
                    ) {
                        Task { await appState.runPreset(preset) }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()

            // Video & OCR
            VStack(spacing: 2) {
                CaptureButton(
                    title: appState.isRecording
                        ? (appState.isRecordingPaused ? "Stop Recording (Paused)" : "Stop Recording")
                        : "Record Video",
                    icon: appState.isRecording ? "stop.circle.fill" : "video.circle",
                    shortcut: "⌘⇧7",
                    tint: appState.isRecording ? .red : nil
                ) {
                    Task { await appState.toggleRecording() }
                }

                if appState.isRecording {
                    CaptureButton(
                        title: appState.isRecordingPaused ? "Resume Recording" : "Pause Recording",
                        icon: appState.isRecordingPaused ? "play.circle.fill" : "pause.circle.fill",
                        shortcut: "",
                        tint: .orange
                    ) {
                        Task {
                            if appState.isRecordingPaused {
                                await appState.resumeRecording()
                            } else {
                                await appState.pauseRecording()
                            }
                        }
                    }

                    CaptureButton(
                        title: "Cancel Recording",
                        icon: "xmark.circle.fill",
                        shortcut: "",
                        tint: .red
                    ) {
                        Task { await appState.cancelRecording(confirm: true) }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            if let last = libraryStore.records.first {
                Divider()
                VStack(spacing: 2) {
                    Text("Share Last Capture")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 6)

                    ForEach(shareManager.destinations, id: \.id) { destination in
                        CaptureButton(
                            title: destination.displayName,
                            icon: "square.and.arrow.up",
                            shortcut: ""
                        ) {
                            Task { await shareManager.share(record: last, destinationID: destination.id) }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
            }

            if let result = shareManager.lastResult {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(result.destinationName): \(result.message) [\(shareManager.lastAttemptCount)x]")
                        .font(.caption2)
                        .foregroundColor(result.status == .success ? .green : .orange)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 4)
                }
            }

            if appState.recentCaptures.contains(where: { $0.mode == .video }) {
                Divider()
                VStack(spacing: 2) {
                    CaptureButton(
                        title: "Export Last Video to GIF",
                        icon: "sparkles.tv",
                        shortcut: ""
                    ) {
                        Task { await appState.exportLastVideoToGIF() }
                    }
                    CaptureButton(
                        title: "Trim Last Video...",
                        icon: "scissors",
                        shortcut: ""
                    ) {
                        Task { await appState.trimLastVideoInteractively() }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }

            Divider()
            VStack(spacing: 2) {
                CaptureButton(
                    title: appState.activeStepCaptureSession == nil ? "Start Step Capture" : "Finish Step Capture",
                    icon: "list.number",
                    shortcut: ""
                ) {
                    if appState.activeStepCaptureSession == nil {
                        appState.startStepCapture()
                    } else if let template = appState.stopStepCaptureAndBuildTemplate() {
                        CapturePreview.showToast(result: CaptureResult(
                            image: nil,
                            mode: .scrolling,
                            fileURL: nil,
                            extractedText: "Generated template with \(template.sections.first?.blocks.count ?? 0) step(s)",
                            timestamp: Date()
                        ))
                    }
                }

                if let template = appState.latestGeneratedTemplate {
                    CaptureButton(
                        title: "Export Last Template Markdown",
                        icon: "doc.plaintext",
                        shortcut: ""
                    ) {
                        appState.exportTemplateMarkdown(templateID: template.id)
                    }
                    CaptureButton(
                        title: "Reveal Last Template",
                        icon: "folder",
                        shortcut: ""
                    ) {
                        appState.revealTemplateInFinder(templateID: template.id)
                    }
                    CaptureButton(
                        title: "Open Templates Settings",
                        icon: "slider.horizontal.3",
                        shortcut: ""
                    ) {
                        showSettingsWindow()
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            // Recording indicator
            if appState.isRecording {
                Divider()
                HStack {
                    Circle()
                        .fill(.red)
                        .frame(width: 8, height: 8)
                        .opacity(appState.recordingDuration.truncatingRemainder(dividingBy: 2) < 1 ? 1 : 0.3)
                        .animation(.easeInOut(duration: 0.5).repeatForever(), value: appState.recordingDuration)
                    Text(formatDuration(appState.recordingDuration))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                    if let remaining = appState.recordingRemainingDuration {
                        Text("• \(formatDuration(remaining)) left")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }

            // Recent captures
            if !appState.recentCaptures.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    Text("Recent")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(appState.recentCaptures.prefix(5)) { capture in
                                RecentCaptureItem(capture: capture)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 8)
                }
            }

            Divider()

            // Footer
            HStack {
                Button("Quit Snippy") {
                    Task {
                        await appState.stopRecordingForQuit()
                        NSApplication.shared.terminate(nil)
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .font(.caption)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(width: 280)
    }

    private func showSettingsWindow() {
        openSettings()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func iconForPreset(_ mode: CaptureActionMode) -> String {
        switch mode {
        case .region: return "crop"
        case .fullScreen: return "display"
        case .window: return "macwindow"
        case .scrolling: return "scroll"
        case .recordingToggle: return "video.circle"
        case .ocr: return "text.viewfinder"
        }
    }
}

// MARK: - Capture Button

struct CaptureButton: View {
    let title: String
    let icon: String
    let shortcut: String
    var tint: Color?
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .frame(width: 20)
                    .foregroundColor(tint ?? .primary)

                Text(title)
                    .foregroundColor(tint ?? .primary)

                Spacer()

                Text(shortcut)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(isHovered ? Color.accentColor.opacity(0.1) : Color.clear)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Recent Capture Item

struct RecentCaptureItem: View {
    let capture: CaptureResult

    var body: some View {
        VStack(spacing: 4) {
            if let thumbnail = capture.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 48, height: 36)
                    .cornerRadius(4)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.2))
                    .frame(width: 48, height: 36)
                    .overlay {
                        Image(systemName: capture.mode == .video ? "video" : "doc")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
            }

            Text(capture.mode.rawValue.prefix(4).capitalized)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
        }
    }
}
