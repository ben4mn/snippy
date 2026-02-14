import SwiftUI
import ServiceManagement
import Carbon.HIToolbox
import UniformTypeIdentifiers

private enum SettingsPane: String, CaseIterable, Identifiable {
    case general
    case capture
    case video
    case presets
    case templates
    case library

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .capture: return "Capture"
        case .video: return "Video"
        case .presets: return "Presets"
        case .templates: return "Templates"
        case .library: return "Library"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "Permissions, startup, and output behavior."
        case .capture: return "Image defaults and screenshot behavior."
        case .video: return "Recording quality, audio, webcam, and effects."
        case .presets: return "Hotkeys and capture action presets."
        case .templates: return "Step capture templates and exports."
        case .library: return "Capture browser, tags, and sharing."
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .capture: return "camera.viewfinder"
        case .video: return "video.fill"
        case .presets: return "slider.horizontal.3"
        case .templates: return "rectangle.3.group.bubble.left.fill"
        case .library: return "books.vertical.fill"
        }
    }

    var color: Color {
        switch self {
        case .general: return .gray
        case .capture: return .blue
        case .video: return .red
        case .presets: return .orange
        case .templates: return .mint
        case .library: return .teal
        }
    }
}

private enum SettingsChrome {
    static let sidebarWidth: CGFloat = 228

    static var canvas: Color {
        Color(nsColor: .windowBackgroundColor)
    }

    static var panel: Color {
        Color(nsColor: .underPageBackgroundColor).opacity(0.72)
    }

    static var panelBorder: Color {
        Color.black.opacity(0.16)
    }
}

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedPane: SettingsPane? = .general

    var body: some View {
        let pane = selectedPane ?? .general
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $selectedPane) { pane in
                SettingsSidebarRow(
                    pane: pane,
                    isSelected: selectedPane == pane
                )
                .tag(pane)
                .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                .listRowBackground(Color.clear)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 212, ideal: SettingsChrome.sidebarWidth, max: 250)
            .background(
                LinearGradient(
                    colors: [
                        SettingsChrome.panel.opacity(0.95),
                        SettingsChrome.canvas.opacity(0.82)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        } detail: {
            VStack(spacing: 0) {
                SettingsPaneHeader(pane: pane)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [
                                SettingsChrome.panel.opacity(0.9),
                                SettingsChrome.canvas.opacity(0.65)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Divider()

                Group {
                    switch pane {
                    case .general:
                        GeneralSettingsView()
                            .environmentObject(appState)
                    case .capture:
                        CaptureSettingsView()
                            .environmentObject(appState)
                    case .video:
                        VideoSettingsView()
                            .environmentObject(appState)
                    case .presets:
                        PresetSettingsView()
                    case .templates:
                        TemplateSettingsView()
                    case .library:
                        LibraryShareSettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .background(
                LinearGradient(
                    colors: [
                        SettingsChrome.canvas,
                        SettingsChrome.canvas.opacity(0.92),
                        SettingsChrome.panel.opacity(0.35)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        .navigationSplitViewStyle(.balanced)
        .frame(width: 1040, height: 680)
    }
}

private struct SettingsSidebarRow: View {
    let pane: SettingsPane
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(pane.color.opacity(isSelected ? 0.23 : 0.12))
                Image(systemName: pane.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(pane.color)
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(pane.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(pane.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? pane.color.opacity(0.14) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isSelected ? pane.color.opacity(0.35) : Color.clear, lineWidth: 1)
        )
    }
}

private struct SettingsPaneHeader: View {
    let pane: SettingsPane

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                pane.color.opacity(0.3),
                                pane.color.opacity(0.14)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: pane.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(pane.color)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("Snippy Settings")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(pane.title)
                    .font(.system(size: 18, weight: .semibold))
                Text(pane.subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }
}

private struct SettingsSectionHeader: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(color.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
            }
            .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
        .textCase(nil)
    }
}

private struct SettingsStatusBadge: View {
    let text: String
    let isPositive: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(isPositive ? .green : .orange)
                .frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(isPositive ? .green : .orange)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background((isPositive ? Color.green : Color.orange).opacity(0.12))
        .clipShape(Capsule())
    }
}

private struct SettingsPanePadding: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
    }
}

private struct SettingsCardRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(SettingsChrome.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(SettingsChrome.panelBorder.opacity(0.18), lineWidth: 1)
            )
    }
}

private extension View {
    func settingsPanePadding() -> some View {
        modifier(SettingsPanePadding())
    }

    func settingsCardRow() -> some View {
        modifier(SettingsCardRow())
    }
}

// MARK: - General

struct GeneralSettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var launchAtLogin = false
    @State private var permissionRefreshToken = UUID()

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Output Directory", text: $appState.outputDirectory)
                        .textFieldStyle(.roundedBorder)

                    Button("Browse...") {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.allowsMultipleSelection = false
                        if panel.runModal() == .OK, let url = panel.url {
                            appState.outputDirectory = url.path
                        }
                    }
                    .buttonStyle(.bordered)
                }

                Toggle("Auto-copy captures to clipboard", isOn: $appState.autoCopyToClipboard)

                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        setLaunchAtLogin(newValue)
                    }
            } header: {
                SettingsSectionHeader(
                    icon: "slider.horizontal.3",
                    color: .gray,
                    title: "App Behavior",
                    subtitle: "Startup and default output behavior."
                )
            }

            Section {
                PermissionStatusRow(
                    title: "Screen Recording",
                    icon: "display",
                    iconColor: .blue,
                    granted: Permissions.hasScreenRecordingPermission()
                ) {
                    Permissions.openPrivacySettings(for: .screenRecording)
                }

                PermissionStatusRow(
                    title: "Accessibility",
                    icon: "figure.wave",
                    iconColor: .orange,
                    granted: Permissions.hasAccessibilityPermission()
                ) {
                    Permissions.openPrivacySettings(for: .accessibility)
                }

                PermissionStatusRow(
                    title: "Microphone",
                    icon: "mic.fill",
                    iconColor: .green,
                    granted: Permissions.microphonePermissionStatus() == .authorized
                ) {
                    Task { @MainActor in
                        await requestMicrophoneAccessFromSettings()
                    }
                }

                PermissionStatusRow(
                    title: "Camera",
                    icon: "video.fill",
                    iconColor: .red,
                    granted: Permissions.cameraPermissionStatus() == .authorized
                ) {
                    Task { @MainActor in
                        await requestCameraAccessFromSettings()
                    }
                }

                PermissionStatusRow(
                    title: "Automation",
                    icon: "arrow.triangle.2.circlepath",
                    iconColor: .mint,
                    granted: true,
                    subtitle: "Granted per target app in System Settings."
                ) {
                    Permissions.openPrivacySettings(for: .automation)
                }

                Button("Refresh Permission Status") {
                    permissionRefreshToken = UUID()
                }
                .buttonStyle(.bordered)
            } header: {
                SettingsSectionHeader(
                    icon: "checkmark.shield",
                    color: .green,
                    title: "Permission Health",
                    subtitle: "Live status and quick links for required macOS permissions."
                )
            }
            .id(permissionRefreshToken)
        }
        .settingsPanePadding()
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to set launch at login: \(error)")
        }
    }

    private func requestMicrophoneAccessFromSettings() async {
        let status = Permissions.microphonePermissionStatus()
        if status == .authorized {
            Permissions.openPrivacySettings(for: .microphone)
            return
        }
        if status == .notDetermined {
            let granted = await Permissions.requestMicrophonePermission()
            permissionRefreshToken = UUID()
            if granted {
                return
            }
        }
        Permissions.openPrivacySettings(for: .microphone)
    }

    private func requestCameraAccessFromSettings() async {
        let status = Permissions.cameraPermissionStatus()
        if status == .authorized {
            Permissions.openPrivacySettings(for: .camera)
            return
        }
        if status == .notDetermined {
            let granted = await Permissions.requestCameraPermission()
            permissionRefreshToken = UUID()
            if granted {
                return
            }
        }
        Permissions.openPrivacySettings(for: .camera)
    }
}

private struct PermissionStatusRow: View {
    let title: String
    var icon: String = "checkmark.shield"
    var iconColor: Color = .secondary
    let granted: Bool
    var subtitle: String? = nil
    let action: () -> Void

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            SettingsStatusBadge(text: granted ? "Granted" : "Missing", isPositive: granted)

            if granted {
                Button("Manage", action: action)
                    .buttonStyle(.bordered)
            } else {
                Button("Grant", action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .settingsCardRow()
    }
}

// MARK: - Capture

struct CaptureSettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section {
                Picker("Image Format", selection: $appState.imageFormat) {
                    ForEach(ImageFormat.allCases, id: \.self) { format in
                        Text(format.rawValue.uppercased()).tag(format)
                    }
                }
                .pickerStyle(.segmented)

                if appState.imageFormat == .jpg {
                    HStack {
                        Text("JPEG Quality")
                        Slider(value: $appState.jpegQuality, in: 0.1...1.0, step: 0.1)
                        Text("\(Int(appState.jpegQuality * 100))%")
                            .frame(width: 40)
                    }
                }

                Toggle("Include cursor in captures", isOn: $appState.includeCursor)
                Toggle("Include window shadow", isOn: $appState.includeWindowShadow)
            } header: {
                SettingsSectionHeader(
                    icon: "camera.viewfinder",
                    color: .blue,
                    title: "Image Capture Defaults",
                    subtitle: "Format, quality, and screenshot rendering options."
                )
            }
        }
        .settingsPanePadding()
    }
}

// MARK: - Video

struct VideoSettingsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var micMonitor = AudioInputMonitor()
    @StateObject private var cameraMonitor = CameraInputMonitor()

    var body: some View {
        Form {
            Section {
                Picker("Video Codec", selection: $appState.videoCodec) {
                    ForEach(VideoCodec.allCases, id: \.self) { codec in
                        Text(codec.displayName).tag(codec)
                    }
                }

                Picker("Frame Rate", selection: $appState.frameRate) {
                    Text("30 fps").tag(30)
                    Text("60 fps").tag(60)
                }
                .pickerStyle(.segmented)
            } header: {
                SettingsSectionHeader(
                    icon: "film.stack",
                    color: .red,
                    title: "Video Quality",
                    subtitle: "Codec and frame-rate used when recording."
                )
            }

            Section {
                Toggle("Capture system audio", isOn: $appState.captureSystemAudio)
                Toggle("Capture microphone", isOn: $appState.captureMicrophone)

                PermissionHintRow(
                    title: "Microphone Permission",
                    icon: "mic.fill",
                    iconColor: .green,
                    granted: Permissions.microphonePermissionStatus() == .authorized
                ) {
                    Task { @MainActor in
                        await ensureMicrophonePermissionForRecording()
                    }
                }

                if appState.captureMicrophone {
                    Picker("Microphone Input", selection: $appState.microphoneDeviceID) {
                        Text("System Default").tag("")
                        ForEach(micMonitor.devices) { device in
                            Text(device.name).tag(device.id)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Input Level")
                            Spacer()
                            Text(micMonitor.isMonitoring ? "Live" : "Idle")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.secondary.opacity(0.2))
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(meterColor)
                                    .frame(width: proxy.size.width * CGFloat(micMonitor.level))
                                    .animation(.linear(duration: 0.08), value: micMonitor.level)
                            }
                        }
                        .frame(height: 10)
                    }
                }
            } header: {
                SettingsSectionHeader(
                    icon: "waveform",
                    color: .green,
                    title: "Audio",
                    subtitle: "System and microphone sources for recordings."
                )
            }

            Section {
                Toggle("Show webcam PiP overlay", isOn: $appState.recordingWebcamOverlayEnabled)

                PermissionHintRow(
                    title: "Camera Permission",
                    icon: "video.fill",
                    iconColor: .red,
                    granted: Permissions.cameraPermissionStatus() == .authorized
                ) {
                    Task { @MainActor in
                        await ensureCameraPermissionForRecording()
                    }
                }

                if appState.recordingWebcamOverlayEnabled {
                    Toggle("Burn webcam into final video", isOn: $appState.recordingWebcamBurnInEnabled)

                    Picker("Webcam Device", selection: $appState.recordingWebcamDeviceID) {
                        Text("System Default").tag("")
                        ForEach(cameraMonitor.devices) { device in
                            Text(device.name).tag(device.id)
                        }
                    }

                    Picker(
                        "Webcam Position",
                        selection: Binding(
                            get: { appState.recordingWebcamOverlayPosition },
                            set: { appState.recordingWebcamOverlayPosition = $0 }
                        )
                    ) {
                        ForEach(RecordingOverlayPosition.allCases, id: \.self) { position in
                            Text(position.displayName).tag(position)
                        }
                    }

                    Picker(
                        "Webcam Size",
                        selection: Binding(
                            get: { appState.recordingWebcamOverlaySize },
                            set: { appState.recordingWebcamOverlaySize = $0 }
                        )
                    ) {
                        ForEach(RecordingOverlaySizePreset.allCases, id: \.self) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }

                    Picker(
                        "Webcam Shape",
                        selection: Binding(
                            get: { appState.recordingWebcamOverlayShape },
                            set: { appState.recordingWebcamOverlayShape = $0 }
                        )
                    ) {
                        ForEach(RecordingOverlayShape.allCases, id: \.self) { shape in
                            Text(shape.displayName).tag(shape)
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(
                    icon: "person.crop.rectangle",
                    color: .pink,
                    title: "Webcam Overlay",
                    subtitle: "Picture-in-picture webcam source and placement."
                )
            }

            Section {
                Toggle("Burn in click ripples", isOn: $appState.recordingClickEffectsEnabled)
                Toggle("Enable draw annotations (hold Option + drag)", isOn: $appState.recordingDrawEffectsEnabled)

                if appState.recordingClickEffectsEnabled {
                    HStack {
                        Text("Click Ripple Duration")
                        Slider(value: $appState.recordingClickEffectDurationSeconds, in: 0.2...1.0, step: 0.05)
                        Text(String(format: "%.2fs", appState.recordingClickEffectDurationSeconds))
                            .frame(width: 52)
                    }
                }

                if appState.recordingDrawEffectsEnabled {
                    HStack {
                        Text("Draw Line Width")
                        Slider(value: $appState.recordingDrawLineWidth, in: 2...10, step: 0.5)
                        Text(String(format: "%.1f", appState.recordingDrawLineWidth))
                            .frame(width: 40)
                    }
                }
            } header: {
                SettingsSectionHeader(
                    icon: "cursorarrow.rays",
                    color: .orange,
                    title: "Cursor and Drawing Effects",
                    subtitle: "Click emphasis and draw-on-screen annotations."
                )
            }

            Section {
                Stepper(
                    value: $appState.maxRecordingDurationSeconds,
                    in: 0...3600,
                    step: 15
                ) {
                    if appState.maxRecordingDurationSeconds == 0 {
                        Text("Max Duration: Unlimited")
                    } else {
                        Text("Max Duration: \(formattedDuration(appState.maxRecordingDurationSeconds))")
                    }
                }
            } header: {
                SettingsSectionHeader(
                    icon: "timer",
                    color: .purple,
                    title: "Limits",
                    subtitle: "Optional maximum recording duration."
                )
            }
        }
        .settingsPanePadding()
        .onAppear {
            refreshMicMonitor()
            cameraMonitor.refreshDevices()
        }
        .onDisappear { micMonitor.stopMonitoring() }
        .onChange(of: appState.captureMicrophone) { _, _ in
            if appState.captureMicrophone {
                Task { @MainActor in
                    await ensureMicrophonePermissionForRecording()
                }
            }
            refreshMicMonitor()
        }
        .onChange(of: appState.microphoneDeviceID) { _, _ in
            refreshMicMonitor()
        }
        .onChange(of: appState.recordingWebcamOverlayEnabled) { _, _ in
            if appState.recordingWebcamOverlayEnabled {
                Task { @MainActor in
                    await ensureCameraPermissionForRecording()
                }
            }
            cameraMonitor.refreshDevices()
        }
    }

    private var meterColor: Color {
        if micMonitor.level > 0.8 { return .red }
        if micMonitor.level > 0.5 { return .orange }
        return .green
    }

    private func refreshMicMonitor() {
        micMonitor.refreshDevices()
        if appState.captureMicrophone {
            micMonitor.startMonitoring(deviceID: appState.microphoneDeviceID)
        } else {
            micMonitor.stopMonitoring()
        }
    }

    private func formattedDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func ensureMicrophonePermissionForRecording() async {
        let status = Permissions.microphonePermissionStatus()
        if status == .authorized {
            return
        }
        if status == .notDetermined {
            _ = await Permissions.requestMicrophonePermission()
        } else {
            Permissions.openPrivacySettings(for: .microphone)
        }
    }

    private func ensureCameraPermissionForRecording() async {
        let status = Permissions.cameraPermissionStatus()
        if status == .authorized {
            return
        }
        if status == .notDetermined {
            _ = await Permissions.requestCameraPermission()
        } else {
            Permissions.openPrivacySettings(for: .camera)
        }
        cameraMonitor.refreshDevices()
    }
}

private struct PermissionHintRow: View {
    let title: String
    var icon: String = "checkmark.shield"
    var iconColor: Color = .secondary
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 18)

            Text(title)
                .foregroundColor(.secondary)
            Spacer()
            SettingsStatusBadge(text: granted ? "Granted" : "Missing", isPositive: granted)
            if !granted {
                Button("Grant Access", action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .settingsCardRow()
    }
}

// MARK: - Presets

struct PresetSettingsView: View {
    @ObservedObject private var presetStore = CapturePresetStore.shared
    @State private var conflictPresetIDs: Set<UUID> = []

    private var keyCodeOptions: [(String, Int64)] {
        HotkeyCombo.selectableKeyCodes.map { (HotkeyCombo.label(for: $0), $0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SettingsSectionHeader(
                    icon: "keyboard.badge.ellipsis",
                    color: .orange,
                    title: "Capture Presets",
                    subtitle: "Customize capture modes, hotkeys, and post-actions."
                )
                Spacer()
                Button("Add Preset") {
                    presetStore.addPreset()
                }
                .buttonStyle(.borderedProminent)
            }

            List {
                ForEach(presetStore.presets) { preset in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label(preset.mode.displayName, systemImage: modeIcon(for: preset.mode))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(modeColor(for: preset.mode))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(modeColor(for: preset.mode).opacity(0.12))
                                .clipShape(Capsule())

                            TextField(
                                "Preset Name",
                                text: Binding(
                                    get: { preset.name },
                                    set: { newValue in
                                        var updated = preset
                                        updated.name = newValue
                                        applyPresetUpdate(updated)
                                    }
                                )
                            )
                            .textFieldStyle(.roundedBorder)

                            if conflictPresetIDs.contains(preset.id) || presetStore.hotkeyConflicts(for: preset.id) {
                                Text("Conflict")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                        }

                        HStack {
                            Picker("Mode", selection: Binding(
                                get: { preset.mode },
                                set: { newValue in
                                    var updated = preset
                                    updated.mode = newValue
                                    applyPresetUpdate(updated)
                                }
                            )) {
                                ForEach(CaptureActionMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }

                            Picker("Hotkey", selection: Binding(
                                get: { preset.hotkey.keyCode },
                                set: { newValue in
                                    var updated = preset
                                    updated.hotkey.keyCode = newValue
                                    applyPresetUpdate(updated)
                                }
                            )) {
                                ForEach(keyCodeOptions, id: \.1) { item in
                                    Text(item.0).tag(item.1)
                                }
                            }
                            .frame(width: 80)

                            Text(preset.hotkey.displayString)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(.secondary)
                                .frame(width: 92)

                            Toggle("Cursor", isOn: Binding(
                                get: { preset.includeCursor },
                                set: { value in
                                    var updated = preset
                                    updated.includeCursor = value
                                    applyPresetUpdate(updated)
                                }
                            ))
                            .toggleStyle(.checkbox)

                            Stepper(
                                value: Binding(
                                    get: { preset.countdownSeconds },
                                    set: { value in
                                        var updated = preset
                                        updated.countdownSeconds = max(0, min(10, value))
                                        applyPresetUpdate(updated)
                                    }
                                ),
                                in: 0...10
                            ) {
                                Text("Delay \(preset.countdownSeconds)s")
                                    .font(.caption)
                            }
                            .frame(width: 120)

                            Toggle("Editor", isOn: Binding(
                                get: { preset.postActionOpenEditor },
                                set: { value in
                                    var updated = preset
                                    updated.postActionOpenEditor = value
                                    applyPresetUpdate(updated)
                                }
                            ))
                            .toggleStyle(.checkbox)

                            Spacer()

                            Button("Delete", role: .destructive) {
                                presetStore.deletePreset(id: preset.id)
                            }
                            .buttonStyle(.plain)
                        }

                        HStack(spacing: 12) {
                            Text("Modifiers")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .frame(width: 56, alignment: .leading)

                            modifierToggle("⌘", isOn: preset.hotkey.command) { value in
                                Task { @MainActor in
                                    var updated = preset
                                    updated.hotkey.command = value
                                    applyPresetUpdate(updated)
                                }
                            }
                            modifierToggle("⇧", isOn: preset.hotkey.shift) { value in
                                Task { @MainActor in
                                    var updated = preset
                                    updated.hotkey.shift = value
                                    applyPresetUpdate(updated)
                                }
                            }
                            modifierToggle("⌥", isOn: preset.hotkey.option) { value in
                                Task { @MainActor in
                                    var updated = preset
                                    updated.hotkey.option = value
                                    applyPresetUpdate(updated)
                                }
                            }
                            modifierToggle("⌃", isOn: preset.hotkey.control) { value in
                                Task { @MainActor in
                                    var updated = preset
                                    updated.hotkey.control = value
                                    applyPresetUpdate(updated)
                                }
                            }
                            Spacer()
                        }
                    }
                    .padding(.vertical, 4)
                    .settingsCardRow()
                }
            }
            .listStyle(.inset)
        }
        .settingsPanePadding()
    }

    private func applyPresetUpdate(_ preset: CapturePreset) {
        let success = presetStore.updatePreset(preset)
        if success {
            conflictPresetIDs.remove(preset.id)
        } else {
            conflictPresetIDs.insert(preset.id)
        }
    }

    private func modifierToggle(_ label: String, isOn: Bool, update: @escaping @Sendable (Bool) -> Void) -> some View {
        Toggle(label, isOn: Binding(
            get: { isOn },
            set: update
        ))
        .toggleStyle(.checkbox)
        .frame(width: 48)
    }

    private func modeIcon(for mode: CaptureActionMode) -> String {
        switch mode {
        case .region: return "crop"
        case .fullScreen: return "display"
        case .window: return "macwindow"
        case .scrolling: return "scroll"
        case .recordingToggle: return "video"
        case .ocr: return "text.viewfinder"
        }
    }

    private func modeColor(for mode: CaptureActionMode) -> Color {
        switch mode {
        case .region, .fullScreen, .window: return .blue
        case .scrolling: return .teal
        case .recordingToggle: return .red
        case .ocr: return .mint
        }
    }
}

// MARK: - Templates

struct TemplateSettingsView: View {
    @ObservedObject private var templateStore = TemplateStore.shared
    @ObservedObject private var library = CaptureLibraryStore.shared
    @State private var selectedTemplateID: UUID?
    @AppStorage("stepTemplateLayout") private var stepTemplateLayoutRawValue: String = TemplateLayout.process.rawValue

    var body: some View {
        Form {
            Section {
                Picker("New Step Capture Layout", selection: $stepTemplateLayoutRawValue) {
                    ForEach(TemplateLayout.allCases) { layout in
                        Text(layout.displayName).tag(layout.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                SettingsSectionHeader(
                    icon: "list.number",
                    color: .mint,
                    title: "Defaults",
                    subtitle: "Layout used when generating new step-capture templates."
                )
            }

            Section {
                HStack {
                    Text("Count")
                    Spacer()
                    Text("\(templateStore.templates.count)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                List(templateStore.templates, selection: $selectedTemplateID) { template in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(template.title)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                            Text(template.layout.displayName)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.mint)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.mint.opacity(0.16))
                                .clipShape(Capsule())
                        }
                        Text("\(templateStepCount(template)) step(s) • \(template.createdAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                .frame(height: 220)
            } header: {
                SettingsSectionHeader(
                    icon: "rectangle.3.group.bubble.left",
                    color: .mint,
                    title: "Stored Templates",
                    subtitle: "Browse and edit saved reusable documentation layouts."
                )
            }

            if let selectedTemplate {
                Section("Template Meta") {
                    TextField(
                        "Title",
                        text: Binding(
                            get: { selectedTemplate.title },
                            set: { templateStore.updateTitle(templateID: selectedTemplate.id, title: $0) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)

                    TextField(
                        "Footer",
                        text: Binding(
                            get: { selectedTemplate.footer ?? "" },
                            set: { templateStore.updateFooter(templateID: selectedTemplate.id, footer: $0) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                }

                if let section = selectedTemplate.sections.first {
                    Section("Steps") {
                        TextField(
                            "Section Heading",
                            text: Binding(
                                get: { section.heading },
                                set: { templateStore.updateSectionHeading(templateID: selectedTemplate.id, sectionID: section.id, heading: $0) }
                            )
                        )
                        .textFieldStyle(.roundedBorder)

                        ForEach(section.blocks.sorted(by: { $0.stepNumber < $1.stepNumber })) { block in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Text("\(block.stepNumber).")
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundColor(.secondary)
                                        .frame(width: 24, alignment: .trailing)

                                    TextField(
                                        "Step Title",
                                        text: Binding(
                                            get: { block.title },
                                            set: { newValue in
                                                templateStore.updateBlock(
                                                    templateID: selectedTemplate.id,
                                                    sectionID: section.id,
                                                    blockID: block.id,
                                                    title: newValue,
                                                    note: block.note
                                                )
                                            }
                                        )
                                    )
                                    .textFieldStyle(.roundedBorder)

                                    Button("↑") {
                                        templateStore.moveBlock(
                                            templateID: selectedTemplate.id,
                                            sectionID: section.id,
                                            blockID: block.id,
                                            direction: -1
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    Button("↓") {
                                        templateStore.moveBlock(
                                            templateID: selectedTemplate.id,
                                            sectionID: section.id,
                                            blockID: block.id,
                                            direction: 1
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    Button("Delete", role: .destructive) {
                                        templateStore.removeBlock(
                                            templateID: selectedTemplate.id,
                                            sectionID: section.id,
                                            blockID: block.id
                                        )
                                    }
                                }

                                TextField(
                                    "Note",
                                    text: Binding(
                                        get: { block.note ?? "" },
                                        set: { newValue in
                                            templateStore.updateBlock(
                                                templateID: selectedTemplate.id,
                                                sectionID: section.id,
                                                blockID: block.id,
                                                title: block.title,
                                                note: newValue
                                            )
                                        }
                                    )
                                )
                                .textFieldStyle(.roundedBorder)
                            }
                            .padding(.vertical, 2)
                        }

                        Button("Add Step") {
                            templateStore.appendBlock(templateID: selectedTemplate.id, sectionID: section.id)
                        }
                    }
                }

                Section("Selected Template") {
                    HStack(spacing: 8) {
                        Button("Reveal in Finder") {
                            templateStore.openInFinder(templateID: selectedTemplate.id)
                        }
                        Button("Export Markdown") {
                            exportTemplateMarkdown(selectedTemplate.id)
                        }
                        Button("Delete", role: .destructive) {
                            templateStore.remove(templateID: selectedTemplate.id)
                            selectedTemplateID = nil
                        }
                    }
                }
            }
        }
        .settingsPanePadding()
    }

    private var selectedTemplate: TemplateDocument? {
        guard let selectedTemplateID else { return nil }
        return templateStore.templates.first(where: { $0.id == selectedTemplateID })
    }

    private func templateStepCount(_ template: TemplateDocument) -> Int {
        template.sections.reduce(0) { $0 + $1.blocks.count }
    }

    private func exportTemplateMarkdown(_ templateID: UUID) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "Snippy_Template.md"
        guard panel.runModal() == .OK else { return }
        guard let destinationURL = panel.url else { return }
        _ = templateStore.exportMarkdown(
            templateID: templateID,
            library: library,
            destinationURL: destinationURL
        )
    }
}

// MARK: - Library & Share

struct LibraryShareSettingsView: View {
    @ObservedObject private var library = CaptureLibraryStore.shared
    @ObservedObject private var shareManager = ShareManager.shared
    @ObservedObject private var templateStore = TemplateStore.shared
    @State private var webhookURL: String = UserDefaults.standard.string(forKey: "snippy.share.webhookURL") ?? ""
    @State private var selectedRecordID: UUID?
    @State private var newTag: String = ""
    @State private var selectedShareDestinationID: String = ShareManager.shared.destinations.first?.id ?? "clipboard"
    @AppStorage("stepTemplateLayout") private var stepTemplateLayoutRawValue: String = TemplateLayout.process.rawValue

    var body: some View {
        Form {
            Section {
                TextField("Search path, app, mode, tag", text: $library.searchText)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Picker("Mode", selection: $library.modeFilter) {
                        ForEach(CaptureLibraryModeFilter.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Favorites", isOn: $library.favoritesOnly)
                        .toggleStyle(.switch)
                }

                Picker("Date", selection: $library.dateFilter) {
                    ForEach(CaptureLibraryDateFilter.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Tag")
                    Spacer()
                    Menu(library.selectedTag.map { "#\($0)" } ?? "All Tags") {
                        Button("All Tags") { library.selectedTag = nil }
                        ForEach(library.availableTags, id: \.self) { tag in
                            Button("#\(tag)") {
                                library.selectedTag = tag
                            }
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(
                    icon: "line.3.horizontal.decrease.circle",
                    color: .teal,
                    title: "Filters",
                    subtitle: "Narrow captures by mode, tags, date, and text."
                )
            }

            Section {
                HStack {
                    Text("Visible captures")
                    Spacer()
                    Text("\(library.filteredRecords.count)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                List(library.filteredRecords, selection: $selectedRecordID) { record in
                    LibraryRecordRow(record: record)
                }
                .frame(height: 230)

                Button("Create Template from Filtered Captures") {
                    createTemplateFromFilteredCaptures()
                }
                .buttonStyle(.borderedProminent)
                .disabled(library.filteredRecords.isEmpty)
            } header: {
                SettingsSectionHeader(
                    icon: "books.vertical",
                    color: .teal,
                    title: "Library",
                    subtitle: "Browse captures and generate templates from the current view."
                )
            }

            if let selectedRecord {
                Section {
                    HStack(spacing: 8) {
                        Button {
                            library.toggleFavorite(id: selectedRecord.id)
                        } label: {
                            Label(selectedRecord.isFavorite ? "Unfavorite" : "Favorite", systemImage: selectedRecord.isFavorite ? "star.slash" : "star")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            openCaptureFile(selectedRecord)
                        } label: {
                            Label("Open", systemImage: "doc")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            revealCaptureFile(selectedRecord)
                        } label: {
                            Label("Reveal", systemImage: "folder")
                        }
                        .buttonStyle(.bordered)
                    }

                    HStack(spacing: 8) {
                        TextField("Add tag", text: $newTag)
                            .textFieldStyle(.roundedBorder)
                        Button("Add") {
                            library.addTag(newTag, to: selectedRecord.id)
                            newTag = ""
                        }
                        .buttonStyle(.bordered)
                    }

                    if !selectedRecord.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(selectedRecord.tags, id: \.self) { tag in
                                    Button("#\(tag)") {
                                        library.removeTag(tag, from: selectedRecord.id)
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Picker("Share To", selection: $selectedShareDestinationID) {
                            ForEach(shareManager.destinations, id: \.id) { destination in
                                Label(destination.displayName, systemImage: shareIcon(for: destination.id))
                                    .tag(destination.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            Task {
                                await shareManager.share(
                                    record: selectedRecord,
                                    destinationID: selectedShareDestinationID
                                )
                            }
                        } label: {
                            Label("Share", systemImage: shareIcon(for: selectedShareDestinationID))
                        }
                        .tint(shareColor(for: selectedShareDestinationID))
                        .buttonStyle(.borderedProminent)
                    }
                } header: {
                    SettingsSectionHeader(
                        icon: "square.and.arrow.up",
                        color: .blue,
                        title: "Selected Capture",
                        subtitle: "Open, tag, favorite, and share the current selection."
                    )
                }
            }

            Section {
                TextField("Webhook URL", text: $webhookURL)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: webhookURL) { _, value in
                        UserDefaults.standard.set(value, forKey: "snippy.share.webhookURL")
                    }

                if let result = shareManager.lastResult {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(result.destinationName): \(result.message) [attempts: \(shareManager.lastAttemptCount)]")
                            .font(.caption)
                            .foregroundColor(result.status == .success ? .green : .orange)
                        if let url = result.url {
                            Text(url.absoluteString)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Text(result.timestamp.formatted(date: .abbreviated, time: .standard))
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        if result.status == .failed, let selectedRecord {
                            Button("Retry Last Destination") {
                                Task {
                                    await shareManager.share(
                                        record: selectedRecord,
                                        destinationID: result.destinationID,
                                        maxAttempts: 2
                                    )
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(
                    icon: "network",
                    color: .indigo,
                    title: "Share Settings",
                    subtitle: "Configure webhook destination and inspect recent share status."
                )
            }
        }
        .settingsPanePadding()
    }

    private func shareIcon(for destinationID: String) -> String {
        switch destinationID {
        case "clipboard":
            return "doc.on.clipboard"
        case "finder":
            return "folder"
        case "mail":
            return "envelope"
        case "webhook":
            return "network"
        case "local-link":
            return "link"
        default:
            return "square.and.arrow.up"
        }
    }

    private func shareColor(for destinationID: String) -> Color {
        switch destinationID {
        case "clipboard":
            return .blue
        case "finder":
            return .teal
        case "mail":
            return .indigo
        case "webhook":
            return .orange
        case "local-link":
            return .mint
        default:
            return .accentColor
        }
    }

    private var selectedRecord: CaptureRecord? {
        guard let selectedRecordID else { return nil }
        return library.records.first(where: { $0.id == selectedRecordID })
    }

    private func openCaptureFile(_ record: CaptureRecord) {
        guard let filePath = record.filePath else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: filePath))
    }

    private func revealCaptureFile(_ record: CaptureRecord) {
        guard let filePath = record.filePath else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: filePath)])
    }

    private func createTemplateFromFilteredCaptures() {
        let layout = TemplateLayout(rawValue: stepTemplateLayoutRawValue) ?? .process
        let title = "Library Template \(Date().formatted(date: .abbreviated, time: .shortened))"
        _ = templateStore.createTemplate(
            from: library.filteredRecords,
            title: title,
            layout: layout
        )
    }
}

private struct LibraryRecordRow: View {
    let record: CaptureRecord

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .foregroundColor(iconColor)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(fileLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(record.mode.displayName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(iconColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(iconColor.opacity(0.14))
                        .clipShape(Capsule())

                    Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if !record.tags.isEmpty {
                Text(record.tags.prefix(2).map { "#\($0)" }.joined(separator: " "))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var fileLabel: String {
        guard let filePath = record.filePath else { return "(no file path)" }
        return URL(fileURLWithPath: filePath).lastPathComponent
    }

    private var iconName: String {
        switch record.mode {
        case .video: return "video"
        case .ocr: return "text.viewfinder"
        case .scrolling: return "scroll"
        default: return "photo"
        }
    }

    private var iconColor: Color {
        if record.isFavorite { return .yellow }
        switch record.mode {
        case .video: return .red
        case .ocr: return .mint
        case .scrolling: return .teal
        default: return .blue
        }
    }
}
