import SwiftUI
@preconcurrency import ScreenCaptureKit
import Combine
@preconcurrency import AVFoundation
import ApplicationServices
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    // MARK: - Capture State
    @Published var isRecording = false
    @Published var recordingDuration: TimeInterval = 0
    @Published var lastCapture: CaptureResult?
    @Published var recentCaptures: [CaptureResult] = []

    // MARK: - Settings
    @AppStorage("outputDirectory") var outputDirectory: String = "~/Pictures/Snippy"
    @AppStorage("imageFormat") var imageFormat: ImageFormat = .png
    @AppStorage("jpegQuality") var jpegQuality: Double = 0.9
    @AppStorage("videoCodec") var videoCodec: VideoCodec = .h264
    @AppStorage("frameRate") var frameRate: Int = 30
    @AppStorage("includeCursor") var includeCursor: Bool = true
    @AppStorage("includeWindowShadow") var includeWindowShadow: Bool = true
    @AppStorage("autoCopyToClipboard") var autoCopyToClipboard: Bool = true
    @AppStorage("captureSystemAudio") var captureSystemAudio: Bool = false
    @AppStorage("captureMicrophone") var captureMicrophone: Bool = false
    @AppStorage("microphoneDeviceID") var microphoneDeviceID: String = ""
    @AppStorage("maxRecordingDurationSeconds") var maxRecordingDurationSeconds: Int = 0
    @AppStorage("recordingWebcamOverlayEnabled") var recordingWebcamOverlayEnabled: Bool = false
    @AppStorage("recordingWebcamDeviceID") var recordingWebcamDeviceID: String = ""
    @AppStorage("recordingWebcamOverlayPosition")
    private var recordingWebcamOverlayPositionRawValue: String = RecordingOverlayPosition.bottomRight.rawValue
    @AppStorage("recordingWebcamOverlaySize")
    private var recordingWebcamOverlaySizeRawValue: String = RecordingOverlaySizePreset.medium.rawValue
    @AppStorage("recordingWebcamOverlayShape")
    private var recordingWebcamOverlayShapeRawValue: String = RecordingOverlayShape.roundedRect.rawValue
    @AppStorage("recordingWebcamBurnInEnabled") var recordingWebcamBurnInEnabled: Bool = true
    @AppStorage("recordingClickEffectsEnabled") var recordingClickEffectsEnabled: Bool = true
    @AppStorage("recordingClickEffectDurationSeconds") var recordingClickEffectDurationSeconds: Double = 0.55
    @AppStorage("recordingDrawEffectsEnabled") var recordingDrawEffectsEnabled: Bool = true
    @AppStorage("recordingDrawLineWidth") var recordingDrawLineWidth: Double = 4.0
    @AppStorage("stepTemplateLayout") private var stepTemplateLayoutRawValue: String = TemplateLayout.process.rawValue

    // MARK: - Engines
    let screenshotCapture = ScreenshotCapture()
    let videoRecorder = VideoRecorder()
    let webcamRecorder = WebcamRecorder()
    let ocrEngine = OCREngine()
    let scrollCapture = ScrollCapture()

    private var recordingTimer: Timer?
    private var isPresentingErrorAlert = false
    private var lastPermissionAlertDate: Date?
    private let defaultRecordingCountdownSeconds = 3
    private var recordingSelectedWindow: SCWindow?
    private var recordingWindowFrame: CGRect?
    private var recordingSegments: [URL] = []
    private var recordingWebcamSegments: [URL] = []
    private var recordingIncludeCursor = true
    private var recordingCaptureMicrophoneEnabled = false
    private var recordingWebcamOverlayActive = false
    private var recordingClickEvents: [RecordingClickEvent] = []
    private var recordingClickGlobalMonitor: Any?
    private var recordingClickLocalMonitor: Any?
    private var recordingDrawStrokes: [RecordingDrawStroke] = []
    private var recordingActiveDrawStroke: RecordingDrawStroke?
    private var recordingDrawGlobalMonitor: Any?
    private var recordingDrawLocalMonitor: Any?
    private var currentSegmentStartUptime: TimeInterval?
    private var accumulatedRecordingDurationBeforeSegment: TimeInterval = 0
    private var stepClickGlobalMonitor: Any?
    private var stepClickLocalMonitor: Any?
    @Published var isRecordingPaused = false
    @Published var recordingRemainingDuration: TimeInterval?
    @Published var isRecordingDrawModeActive = false
    @Published var activeStepCaptureSession: StepCaptureSession?
    @Published var latestGeneratedTemplate: TemplateDocument?
    let presetStore = CapturePresetStore.shared
    let libraryStore = CaptureLibraryStore.shared
    let templateStore = TemplateStore.shared

    init() {
        videoRecorder.onStreamStopped = { [weak self] error in
            self?.handleUnexpectedStreamStop(error)
        }
        hydrateRecentCapturesFromLibrary()
    }

    // MARK: - Resolved Output Directory
    var resolvedOutputDirectory: URL {
        let path = (outputDirectory as NSString).expandingTildeInPath
        return URL(fileURLWithPath: path)
    }

    var recordingWebcamOverlayPosition: RecordingOverlayPosition {
        get {
            RecordingOverlayPosition(rawValue: recordingWebcamOverlayPositionRawValue) ?? .bottomRight
        }
        set {
            recordingWebcamOverlayPositionRawValue = newValue.rawValue
        }
    }

    var recordingWebcamOverlaySize: RecordingOverlaySizePreset {
        get {
            RecordingOverlaySizePreset(rawValue: recordingWebcamOverlaySizeRawValue) ?? .medium
        }
        set {
            recordingWebcamOverlaySizeRawValue = newValue.rawValue
        }
    }

    var recordingWebcamOverlayShape: RecordingOverlayShape {
        get {
            RecordingOverlayShape(rawValue: recordingWebcamOverlayShapeRawValue) ?? .roundedRect
        }
        set {
            recordingWebcamOverlayShapeRawValue = newValue.rawValue
        }
    }

    // MARK: - Actions

    func captureFullScreen(
        includeCursorOverride: Bool? = nil,
        openInEditor: Bool = true
    ) async {
        guard ensureScreenRecordingPermission() else { return }
        do {
            let image = try await screenshotCapture.captureFullScreen(
                includeCursor: includeCursorOverride ?? includeCursor
            )
            handleCapturedImage(image, mode: .fullScreen, openInEditor: openInEditor)
        } catch {
            handleError(error, context: "Full screen capture")
        }
    }

    func captureWindow(
        includeCursorOverride: Bool? = nil,
        openInEditor: Bool = true
    ) async {
        guard ensureScreenRecordingPermission() else { return }
        WindowPicker.show(purpose: .captureImage) { [weak self] window in
            guard let self, let window else { return }
            Task { @MainActor in
                do {
                    let image = try await self.screenshotCapture.captureWindow(
                        window,
                        includeShadow: self.includeWindowShadow,
                        includeCursor: includeCursorOverride ?? self.includeCursor
                    )
                    self.handleCapturedImage(image, mode: .window, openInEditor: openInEditor)
                } catch {
                    self.handleError(error, context: "Window capture")
                }
            }
        }
    }

    func captureRegion(
        includeCursorOverride: Bool? = nil,
        openInEditor: Bool = true
    ) async {
        guard ensureScreenRecordingPermission() else { return }
        RegionSelector.beginSelection { [weak self] rect in
            guard let self, let rect else { return }
            Task { @MainActor in
                do {
                    let image = try await self.screenshotCapture.captureRegion(
                        rect,
                        includeCursor: includeCursorOverride ?? self.includeCursor
                    )
                    self.handleCapturedImage(image, mode: .region, openInEditor: openInEditor)
                } catch {
                    self.handleError(error, context: "Region capture")
                }
            }
        }
    }

    func captureScrolling(openInEditor: Bool = true) async {
        do {
            guard let url = BrowserBridge.getFrontmostBrowserURL() else {
                print("Could not get browser URL")
                return
            }
            let image = try await scrollCapture.captureFullPage(url: url)
            handleCapturedImage(image, mode: .scrolling, openInEditor: openInEditor)
        } catch {
            handleError(error, context: "Scrolling capture")
        }
    }

    func captureOCR() async {
        guard ensureScreenRecordingPermission() else { return }
        RegionSelector.beginSelection { [weak self] rect in
            guard let self, let rect else { return }
            Task { @MainActor in
                do {
                    let image = try await self.screenshotCapture.captureRegion(
                        rect,
                        includeCursor: false
                    )
                    let text = try self.ocrEngine.recognizeText(in: image)
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    let result = CaptureResult(
                        image: image,
                        mode: .ocr,
                        extractedText: text,
                        timestamp: Date()
                    )
                    self.addCaptureResult(result)
                    CapturePreview.showToast(result: result)
                } catch {
                    self.handleError(error, context: "OCR capture")
                }
            }
        }
    }

    func toggleRecording() async {
        if isRecording {
            await stopRecording()
        } else {
            await startRecording()
        }
    }

    func runPreset(_ preset: CapturePreset) async {
        switch preset.mode {
        case .region:
            await captureRegion(
                includeCursorOverride: preset.includeCursor,
                openInEditor: preset.postActionOpenEditor
            )
        case .fullScreen:
            await captureFullScreen(
                includeCursorOverride: preset.includeCursor,
                openInEditor: preset.postActionOpenEditor
            )
        case .window:
            await captureWindow(
                includeCursorOverride: preset.includeCursor,
                openInEditor: preset.postActionOpenEditor
            )
        case .scrolling:
            await captureScrolling(openInEditor: preset.postActionOpenEditor)
        case .recordingToggle:
            if isRecording {
                await stopRecording()
            } else {
                await startRecording(
                    countdownSecondsOverride: preset.countdownSeconds,
                    includeCursorOverride: preset.includeCursor
                )
            }
        case .ocr:
            await captureOCR()
        }
    }

    func startStepCapture(title: String = "Step Capture") {
        activeStepCaptureSession = StepCaptureSession(title: title)
        startStepClickMonitoring()
    }

    func stopStepCaptureAndBuildTemplate() -> TemplateDocument? {
        guard let session = activeStepCaptureSession else { return nil }
        stopStepClickMonitoring()
        activeStepCaptureSession = nil
        let template = TemplateComposer.fromStepSession(session, layout: stepTemplateLayout)
        templateStore.save(template)
        latestGeneratedTemplate = template
        return template
    }

    func exportTemplateMarkdown(templateID: UUID) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "Snippy_Template.md"
        guard panel.runModal() == .OK else { return }
        guard let destinationURL = panel.url else { return }
        if let url = templateStore.exportMarkdown(
            templateID: templateID,
            library: libraryStore,
            destinationURL: destinationURL
        ) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func revealTemplateInFinder(templateID: UUID) {
        templateStore.openInFinder(templateID: templateID)
    }

    func exportLastVideoToGIF() async {
        guard let lastVideo = latestVideoURL() else { return }
        let outputURL = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: "gif"
        )
        do {
            try await VideoPostProcessor.exportGIF(from: lastVideo, outputURL: outputURL)
            let result = CaptureResult(
                image: nil,
                mode: .video,
                fileURL: outputURL,
                extractedText: "GIF exported",
                timestamp: Date()
            )
            addCaptureResult(result)
            CapturePreview.showToast(result: result)
        } catch {
            handleError(error, context: "Export GIF")
        }
    }

    func trimLastVideoByOneSecond() async {
        guard let lastVideo = latestVideoURL() else { return }
        let outputURL = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: "mp4"
        )
        do {
            let asset = AVURLAsset(url: lastVideo)
            let duration = try await asset.load(.duration).seconds
            try await VideoPostProcessor.trimVideo(
                inputURL: lastVideo,
                outputURL: outputURL,
                startSeconds: 1,
                endSeconds: max(1.5, duration - 1)
            )
            let result = CaptureResult(
                image: nil,
                mode: .video,
                fileURL: outputURL,
                extractedText: "Trimmed video",
                timestamp: Date()
            )
            addCaptureResult(result)
            CapturePreview.showToast(result: result)
        } catch {
            handleError(error, context: "Trim Video")
        }
    }

    func trimLastVideoInteractively() async {
        guard let lastVideo = latestVideoURL() else { return }

        do {
            let asset = AVURLAsset(url: lastVideo)
            let duration = try await asset.load(.duration).seconds
            guard duration > 0.2 else {
                handleError(CaptureError.videoRecordingFailed("Video duration too short to trim"), context: "Trim Video")
                return
            }

            guard let range = promptTrimRange(totalDuration: duration) else { return }

            let outputURL = FileManagerHelpers.generateOutputURL(
                directory: resolvedOutputDirectory,
                extension: "mp4"
            )
            try await VideoPostProcessor.trimVideo(
                inputURL: lastVideo,
                outputURL: outputURL,
                startSeconds: range.start,
                endSeconds: range.end
            )

            let result = CaptureResult(
                image: nil,
                mode: .video,
                fileURL: outputURL,
                extractedText: "Trimmed video \(String(format: "%.2f", range.start))s-\(String(format: "%.2f", range.end))s",
                timestamp: Date()
            )
            addCaptureResult(result)
            CapturePreview.showToast(result: result)
        } catch {
            handleError(error, context: "Trim Video")
        }
    }

    func startRecording(
        countdownSecondsOverride: Int? = nil,
        includeCursorOverride: Bool? = nil
    ) async {
        guard ensureScreenRecordingPermission() else { return }
        guard let microphoneEnabled = await resolveRecordingMicrophonePreference() else { return }
        let webcamOverlayEnabled = await resolveRecordingWebcamOverlayPreference()
        recordingCaptureMicrophoneEnabled = microphoneEnabled
        recordingWebcamOverlayActive = webcamOverlayEnabled
        recordingIncludeCursor = includeCursorOverride ?? includeCursor
        recordingClickEvents.removeAll()
        recordingDrawStrokes.removeAll()
        recordingActiveDrawStroke = nil
        isRecordingDrawModeActive = false
        accumulatedRecordingDurationBeforeSegment = 0
        currentSegmentStartUptime = nil
        recordingWebcamSegments.removeAll()
        NSLog("[Snippy] Record Video clicked")
        WindowPicker.show(purpose: .recordVideo) { [weak self] window in
            guard let self else { return }
            guard let window else {
                self.cleanupRecordingSession()
                self.presentErrorAlert(
                    message: "No window was selected. Please choose a window to start recording.",
                    offersSettingsShortcut: false
                )
                return
            }
            Task { @MainActor in
                let selectedWindow = await self.refreshWindowMetadata(window)
                let didActivate = self.bringSelectedWindowToFront(selectedWindow)
                let appName = selectedWindow.owningApplication?.applicationName ?? "Window"
                let title = selectedWindow.title?.isEmpty == false ? selectedWindow.title! : "Untitled"
                RecordingStatusBanner.show(
                    message: didActivate
                        ? "Recording \(appName) — \(title)"
                        : "Recording \(appName) — \(title) (couldn't raise window)",
                    isWarning: !didActivate
                )

                let windowFrame = self.resolvedWindowFrame(for: selectedWindow) ?? selectedWindow.frame
                await RecordingGuideOverlay.prepareForRecording(
                    in: windowFrame,
                    countdownSeconds: countdownSecondsOverride ?? self.defaultRecordingCountdownSeconds
                )

                self.recordingSelectedWindow = selectedWindow
                self.recordingWindowFrame = windowFrame
                self.recordingSegments.removeAll()
                self.recordingWebcamSegments.removeAll()
                self.isRecordingPaused = false
                do {
                    try await self.startRecordingSegment(window: selectedWindow)
                    self.markRecordingStarted(region: windowFrame)
                } catch {
                    RecordingGuideOverlay.hideAll()
                    self.handleError(error, context: "Video recording")
                }
            }
        }
    }

    func stopRecording() async {
        do {
            finalizeActiveDrawStrokeIfNeeded()
            if isRecordingPaused {
                try await stopWebcamSegmentIfNeeded()
                let outputURL = try await finalizeRecordingFromSegments()
                await completeRecording(with: outputURL)
                return
            }

            let currentSegmentURL = try await videoRecorder.stopRecording()
            try await stopWebcamSegmentIfNeeded()
            closeActiveSegmentTiming()
            recordingSegments.append(currentSegmentURL)
            let outputURL = try await finalizeRecordingFromSegments()
            await completeRecording(with: outputURL)
        } catch {
            let fallbackURL = recoverLatestRecordingOutput()
            await videoRecorder.abortRecordingIfNeeded()
            webcamRecorder.abortRecordingIfNeeded()
            if let fallbackURL {
                await completeRecording(with: fallbackURL)
                return
            }
            handleError(error, context: "Stopping recording")
            resetRecordingUI()
            cleanupRecordingSession()
        }
    }

    func stopRecordingForQuit() async {
        if isRecording {
            finalizeActiveDrawStrokeIfNeeded()
            await videoRecorder.abortRecordingIfNeeded()
            webcamRecorder.abortRecordingIfNeeded()
            removeRecordingSegmentsFromDisk()
            resetRecordingUI()
            cleanupRecordingSession()
        }
        stopRecordingClickMonitoring()
        stopRecordingDrawMonitoring()
        RecordingClickOverlay.hideAll()
        RecordingDrawOverlay.hide()
        RecordingWebcamOverlay.hide()
        stopStepClickMonitoring()
    }

    func pauseRecording() async {
        guard isRecording, !isRecordingPaused else { return }
        do {
            finalizeActiveDrawStrokeIfNeeded()
            let segment = try await videoRecorder.stopRecording()
            try await stopWebcamSegmentIfNeeded()
            closeActiveSegmentTiming()
            recordingSegments.append(segment)
            isRecordingPaused = true
        } catch {
            let fallbackURL = recoverLatestRecordingOutput()
            await videoRecorder.abortRecordingIfNeeded()
            webcamRecorder.abortRecordingIfNeeded()
            if let fallbackURL {
                await completeRecording(with: fallbackURL)
                return
            }
            handleError(error, context: "Pausing recording")
            resetRecordingUI()
            cleanupRecordingSession()
        }
    }

    func resumeRecording() async {
        guard isRecording, isRecordingPaused else { return }
        guard let window = recordingSelectedWindow else {
            handleError(CaptureError.videoRecordingFailed("No selected window"), context: "Resume recording")
            return
        }

        do {
            let refreshedWindow = await refreshWindowMetadata(window)
            recordingSelectedWindow = refreshedWindow
            if let frame = resolvedWindowFrame(for: refreshedWindow) {
                recordingWindowFrame = frame
                RecordingGuideOverlay.showFrame(in: frame)
                refreshRecordingDrawOverlay()
                if recordingWebcamOverlayActive {
                    RecordingWebcamOverlay.show(
                        in: frame,
                        deviceID: recordingWebcamDeviceID,
                        position: recordingWebcamOverlayPosition,
                        sizePreset: recordingWebcamOverlaySize,
                        shape: recordingWebcamOverlayShape
                    )
                }
            }
            try await startRecordingSegment(window: refreshedWindow)
            isRecordingPaused = false
        } catch {
            let fallbackURL = recoverLatestRecordingOutput()
            await videoRecorder.abortRecordingIfNeeded()
            webcamRecorder.abortRecordingIfNeeded()
            if let fallbackURL {
                await completeRecording(with: fallbackURL)
                return
            }
            handleError(error, context: "Resuming recording")
            resetRecordingUI()
            cleanupRecordingSession()
        }
    }

    func cancelRecording(confirm: Bool = true) async {
        if confirm, !confirmRecordingCancellation() {
            return
        }
        finalizeActiveDrawStrokeIfNeeded()
        await videoRecorder.abortRecordingIfNeeded()
        webcamRecorder.abortRecordingIfNeeded()
        removeRecordingSegmentsFromDisk()
        resetRecordingUI()
        cleanupRecordingSession()
    }

    // MARK: - Error Handling

    private func handleError(_ error: Error, context: String) {
        let nsError = error as NSError
        print("\(context): \(error) [domain=\(nsError.domain) code=\(nsError.code)]")

        if nsError.domain == SCStreamErrorDomain, nsError.code == -3801 {
            // ScreenCaptureKit explicit "User Declined"
            if Permissions.hasScreenRecordingPermission() {
                presentScreenRecordingRestartAlert()
            } else {
                presentScreenRecordingPermissionAlert()
            }
            return
        }

        // Apple Events "not authorized to send Apple events"
        if nsError.domain == NSOSStatusErrorDomain, nsError.code == -1743 {
            presentAutomationPermissionAlert()
            return
        }

        let lowercasedDescription = error.localizedDescription.lowercased()
        if lowercasedDescription.contains("screen") ||
            lowercasedDescription.contains("capture access") ||
            lowercasedDescription.contains("permission") ||
            lowercasedDescription.contains("denied") ||
            lowercasedDescription.contains("not authorized") {
            presentScreenRecordingPermissionAlert()
            return
        }
        presentErrorAlert(message: "\(context): \(error.localizedDescription)", offersSettingsShortcut: false)
    }

    // MARK: - Private

    private func handleCapturedImage(_ image: CGImage, mode: CaptureMode, openInEditor: Bool) {
        var result = CaptureResult(image: image, mode: mode, timestamp: Date())

        if autoCopyToClipboard {
            copyImageToClipboard(image)
        }

        result.fileURL = saveImageToFile(image, result: result)
        addCaptureResult(result)
        if openInEditor {
            EditorWindowManager.shared.openEditor(image: image, mode: mode)
        }
        CapturePreview.showToast(result: result)
    }

    private func copyImageToClipboard(_ image: CGImage) {
        let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([nsImage])
    }

    @discardableResult
    private func saveImageToFile(_ image: CGImage, result: CaptureResult) -> URL {
        let url = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: imageFormat.fileExtension
        )
        ImageProcessor.save(image, to: url, format: imageFormat, jpegQuality: jpegQuality)
        return url
    }

    private func addCaptureResult(_ result: CaptureResult) {
        recentCaptures.insert(result, at: 0)
        if recentCaptures.count > 10 {
            recentCaptures.removeLast()
        }
        lastCapture = result
        libraryStore.recordCapture(result: result)
        let nextStep = (activeStepCaptureSession?.events.count ?? 0) + 1
        activeStepCaptureSession?.addEvent(
            title: "Step \(nextStep)",
            captureRecordID: result.id
        )
    }

    private func markRecordingStarted(region: CGRect) {
        recordingWindowFrame = region
        RecordingIndicator.hide()
        RecordingGuideOverlay.showFrame(in: region)
        isRecording = true
        recordingDuration = 0
        recordingRemainingDuration = maxRecordingDurationSeconds > 0 ? TimeInterval(maxRecordingDurationSeconds) : nil
        startRecordingClickMonitoring()
        startRecordingDrawMonitoring()
        if recordingDrawEffectsEnabled {
            RecordingDrawOverlay.show(in: region, lineWidth: CGFloat(recordingDrawLineWidth))
            refreshRecordingDrawOverlay()
        }
        if recordingWebcamOverlayActive {
            RecordingWebcamOverlay.show(
                in: region,
                deviceID: recordingWebcamDeviceID,
                position: recordingWebcamOverlayPosition,
                sizePreset: recordingWebcamOverlaySize,
                shape: recordingWebcamOverlayShape
            )
        }
        startRecordingTimer()
        RecordingIndicator.show(appState: self)
    }

    private func startRecordingTimer() {
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.isRecordingPaused {
                    return
                }
                if self.isRecording && !self.videoRecorder.hasActiveCapture {
                    self.resetRecordingUI()
                    return
                }
                self.recordingDuration += 1
                if self.maxRecordingDurationSeconds > 0 {
                    let remaining = max(0, Double(self.maxRecordingDurationSeconds) - self.recordingDuration)
                    self.recordingRemainingDuration = remaining
                    if remaining <= 0 {
                        Task { @MainActor in
                            await self.stopRecording()
                        }
                    }
                }
            }
        }
    }

    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
        recordingDuration = 0
        recordingRemainingDuration = nil
    }

    private func resetRecordingUI() {
        isRecording = false
        isRecordingPaused = false
        isRecordingDrawModeActive = false
        stopRecordingTimer()
        stopRecordingClickMonitoring()
        stopRecordingDrawMonitoring()
        RecordingIndicator.hide()
        RecordingClickOverlay.hideAll()
        RecordingDrawOverlay.hide()
        RecordingWebcamOverlay.hide()
        RecordingGuideOverlay.hideAll()
    }

    private func handleUnexpectedStreamStop(_ error: Error?) {
        guard isRecording else { return }
        resetRecordingUI()
        cleanupRecordingSession()
        if let error {
            handleError(error, context: "Video recording stopped unexpectedly")
        }
    }

    private func ensureScreenRecordingPermission() -> Bool {
        switch Permissions.requestScreenRecordingPermission() {
        case .granted:
            return true
        case .denied:
            presentScreenRecordingPermissionAlert()
            return false
        case .grantedRequiresRestart:
            presentScreenRecordingRestartAlert()
            return false
        }
    }

    private func presentScreenRecordingPermissionAlert() {
        let now = Date()
        if let lastPermissionAlertDate, now.timeIntervalSince(lastPermissionAlertDate) < 1.0 {
            return
        }
        lastPermissionAlertDate = now

        let message = """
        Screen Recording permission is required.

        Go to System Settings > Privacy & Security > Screen Recording, and enable Snippy. You may need to toggle it off and on after updates.
        """
        presentErrorAlert(message: message, offersSettingsShortcut: true)
    }

    private func presentScreenRecordingRestartAlert() {
        guard !isPresentingErrorAlert else { return }
        isPresentingErrorAlert = true
        defer { isPresentingErrorAlert = false }

        let alert = NSAlert()
        alert.messageText = "Snippy"
        alert.informativeText = """
        Screen Recording permission was granted, but macOS still requires Snippy to relaunch before captures can run.
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Relaunch Snippy")
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "OK")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            relaunchApplication()
        } else if response == .alertSecondButtonReturn {
            Permissions.openPrivacySettings(for: .screenRecording)
        }
    }

    private func presentAutomationPermissionAlert() {
        let message = """
        Browser automation permission is required for scrolling capture.

        Go to System Settings > Privacy & Security > Automation, then allow Snippy to control your browser.
        """
        presentErrorAlert(message: message, offersSettingsShortcut: false)
        Permissions.openPrivacySettings(for: .automation)
    }

    private func presentErrorAlert(message: String, offersSettingsShortcut: Bool) {
        guard !isPresentingErrorAlert else { return }
        isPresentingErrorAlert = true
        defer { isPresentingErrorAlert = false }

        let alert = NSAlert()
        alert.messageText = "Snippy"
        alert.informativeText = message
        alert.alertStyle = .warning

        if offersSettingsShortcut {
            alert.addButton(withTitle: "Open Settings")
        }
        alert.addButton(withTitle: "OK")

        let response = alert.runModal()
        if offersSettingsShortcut, response == .alertFirstButtonReturn {
            Permissions.openPrivacySettings(for: .screenRecording)
        }
    }

    private func relaunchApplication() {
        let appURL = Bundle.main.bundleURL
        NSWorkspace.shared.openApplication(at: appURL, configuration: .init()) { _, error in
            if let error {
                print("Failed to relaunch Snippy: \(error)")
                return
            }
            NSApplication.shared.terminate(nil)
        }
    }

    private func bringSelectedWindowToFront(_ window: SCWindow) -> Bool {
        guard let app = window.owningApplication else { return false }
        let pid = pid_t(app.processID)

        let activated = NSRunningApplication(processIdentifier: pid)?
            .activate(options: [.activateAllWindows, .activateIgnoringOtherApps]) ?? false
        if activated {
            return true
        }

        guard Permissions.hasAccessibilityPermission() else {
            return false
        }

        return raiseWindowViaAccessibility(window, pid: pid)
    }

    private func raiseWindowViaAccessibility(_ window: SCWindow, pid: pid_t) -> Bool {
        let appElement = AXUIElementCreateApplication(pid)
        var windowListRef: CFTypeRef?
        let copyResult = AXUIElementCopyAttributeValue(
            appElement,
            kAXWindowsAttribute as CFString,
            &windowListRef
        )
        guard copyResult == .success,
              let windows = windowListRef as? [AXUIElement] else {
            return false
        }

        let targetTitle = window.title ?? ""
        for axWindow in windows {
            var titleRef: CFTypeRef?
            let titleResult = AXUIElementCopyAttributeValue(
                axWindow,
                kAXTitleAttribute as CFString,
                &titleRef
            )
            let title = (titleResult == .success ? titleRef as? String : nil) ?? ""
            if title == targetTitle {
                return AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString) == .success
            }
        }
        return false
    }

    private func refreshWindowMetadata(_ window: SCWindow) async -> SCWindow {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                true,
                onScreenWindowsOnly: true
            )
            if let refreshed = content.windows.first(where: { $0.windowID == window.windowID }) {
                return refreshed
            }
        } catch {
            NSLog("[Snippy] Failed to refresh window metadata: %@", error.localizedDescription)
        }
        return window
    }

    private func resolvedWindowFrame(for window: SCWindow) -> CGRect? {
        guard let infoList = CGWindowListCopyWindowInfo(
            [.optionIncludingWindow],
            window.windowID
        ) as? [[String: Any]],
        let info = infoList.first,
        let bounds = info[kCGWindowBounds as String] as? NSDictionary,
        let rect = CGRect(dictionaryRepresentation: bounds),
        rect.width > 1,
        rect.height > 1 else {
            return nil
        }
        return rect
    }

    private func currentRecordingWindowFrame() -> CGRect? {
        if let recordingWindowFrame, recordingWindowFrame.width > 1, recordingWindowFrame.height > 1 {
            return recordingWindowFrame
        }
        if let selectedWindow = recordingSelectedWindow {
            return selectedWindow.frame
        }
        return nil
    }

    private func startRecordingSegment(
        window: SCWindow
    ) async throws {
        let outputURL = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: "mp4"
        )
        try await videoRecorder.startRecording(
            window: window,
            region: nil,
            outputURL: outputURL,
            frameRate: frameRate,
            codec: videoCodec,
            includeCursor: recordingIncludeCursor,
            captureAudio: captureSystemAudio,
            captureMicrophone: recordingCaptureMicrophoneEnabled,
            microphoneDeviceID: recordingCaptureMicrophoneEnabled ? microphoneDeviceID : nil
        )
        try startWebcamSegmentIfNeeded()
        currentSegmentStartUptime = ProcessInfo.processInfo.systemUptime
    }

    private func startWebcamSegmentIfNeeded() throws {
        guard recordingWebcamOverlayActive, recordingWebcamBurnInEnabled else { return }
        let outputURL = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: "mov"
        )
        try webcamRecorder.startRecording(
            deviceID: recordingWebcamDeviceID,
            outputURL: outputURL
        )
    }

    private func stopWebcamSegmentIfNeeded() async throws {
        guard recordingWebcamOverlayActive, recordingWebcamBurnInEnabled else { return }
        guard webcamRecorder.isRecording else { return }
        let segmentURL = try await webcamRecorder.stopRecording()
        recordingWebcamSegments.append(segmentURL)
    }

    private func finalizeRecordingFromSegments() async throws -> URL {
        guard !recordingSegments.isEmpty else {
            throw CaptureError.videoRecordingFailed("No recording segments found")
        }

        if recordingSegments.count == 1 {
            return recordingSegments[0]
        }

        let mergedURL = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: "mp4"
        )
        try await mergeVideoSegments(recordingSegments, outputURL: mergedURL)
        for segment in recordingSegments {
            try? FileManager.default.removeItem(at: segment)
        }
        return mergedURL
    }

    private func mergeVideoSegments(_ segments: [URL], outputURL: URL) async throws {
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw CaptureError.videoRecordingFailed("Failed to create composition track")
        }
        let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)

        var cursor = CMTime.zero
        for url in segments {
            let asset = AVURLAsset(url: url)
            guard let sourceTrack = try await asset.loadTracks(withMediaType: .video).first else { continue }
            let timeRange = CMTimeRange(start: .zero, duration: try await asset.load(.duration))
            try videoTrack.insertTimeRange(timeRange, of: sourceTrack, at: cursor)
            if let sourceAudioTrack = try await asset.loadTracks(withMediaType: .audio).first {
                try? audioTrack?.insertTimeRange(timeRange, of: sourceAudioTrack, at: cursor)
            }
            cursor = CMTimeAdd(cursor, timeRange.duration)
        }

        try? FileManager.default.removeItem(at: outputURL)
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw CaptureError.videoRecordingFailed("Failed to create exporter")
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.shouldOptimizeForNetworkUse = true
        await exporter.export()

        if exporter.status != .completed {
            throw exporter.error ?? CaptureError.videoRecordingFailed("Failed to merge recording segments")
        }
    }

    private func completeRecording(with outputURL: URL) async {
        resetRecordingUI()
        let finalizedURL = await finalizeRecordingEffectsIfNeeded(outputURL)
        let result = CaptureResult(
            image: nil,
            mode: .video,
            fileURL: finalizedURL,
            timestamp: Date()
        )
        addCaptureResult(result)
        CapturePreview.showToast(result: result)
        cleanupRecordingSession()
    }

    private func cleanupRecordingSession() {
        recordingSelectedWindow = nil
        recordingWindowFrame = nil
        recordingSegments.removeAll()
        recordingWebcamSegments.removeAll()
        isRecordingPaused = false
        recordingCaptureMicrophoneEnabled = false
        recordingIncludeCursor = includeCursor
        recordingWebcamOverlayActive = false
        recordingClickEvents.removeAll()
        recordingDrawStrokes.removeAll()
        recordingActiveDrawStroke = nil
        isRecordingDrawModeActive = false
        currentSegmentStartUptime = nil
        accumulatedRecordingDurationBeforeSegment = 0
        recordingRemainingDuration = nil
    }

    private func finalizeRecordingEffectsIfNeeded(_ videoURL: URL) async -> URL {
        var workingURL = videoURL

        if recordingWebcamOverlayActive,
           recordingWebcamBurnInEnabled,
           let webcamURL = try? await finalizeWebcamSegments() {
            let webcamProcessedURL = FileManagerHelpers.generateOutputURL(
                directory: resolvedOutputDirectory,
                extension: "mp4"
            )
            do {
                try await VideoPostProcessor.burnInWebcamOverlay(
                    from: workingURL,
                    webcamURL: webcamURL,
                    outputURL: webcamProcessedURL,
                    position: recordingWebcamOverlayPosition,
                    sizePreset: recordingWebcamOverlaySize
                )
                try? FileManager.default.removeItem(at: workingURL)
                try? FileManager.default.removeItem(at: webcamURL)
                workingURL = webcamProcessedURL
            } catch {
                handleError(error, context: "Applying webcam PiP")
                try? FileManager.default.removeItem(at: webcamProcessedURL)
            }
        }

        if recordingClickEffectsEnabled, !recordingClickEvents.isEmpty {
            let clickProcessedURL = FileManagerHelpers.generateOutputURL(
                directory: resolvedOutputDirectory,
                extension: "mp4"
            )
            do {
                try await VideoPostProcessor.burnInClickRipples(
                    from: workingURL,
                    outputURL: clickProcessedURL,
                    events: recordingClickEvents,
                    effectDuration: max(0.2, recordingClickEffectDurationSeconds)
                )
                try? FileManager.default.removeItem(at: workingURL)
                workingURL = clickProcessedURL
            } catch {
                handleError(error, context: "Applying click effects")
                try? FileManager.default.removeItem(at: clickProcessedURL)
            }
        }

        if recordingDrawEffectsEnabled, !recordingDrawStrokes.isEmpty {
            let drawProcessedURL = FileManagerHelpers.generateOutputURL(
                directory: resolvedOutputDirectory,
                extension: "mp4"
            )
            do {
                try await VideoPostProcessor.burnInDrawStrokes(
                    from: workingURL,
                    outputURL: drawProcessedURL,
                    strokes: recordingDrawStrokes,
                    lineWidth: max(2, CGFloat(recordingDrawLineWidth))
                )
                try? FileManager.default.removeItem(at: workingURL)
                workingURL = drawProcessedURL
            } catch {
                handleError(error, context: "Applying draw annotations")
                try? FileManager.default.removeItem(at: drawProcessedURL)
            }
        }

        return workingURL
    }

    private func finalizeWebcamSegments() async throws -> URL {
        guard !recordingWebcamSegments.isEmpty else {
            throw CaptureError.videoRecordingFailed("No webcam recording segments found")
        }
        if recordingWebcamSegments.count == 1 {
            return recordingWebcamSegments[0]
        }
        let mergedURL = FileManagerHelpers.generateOutputURL(
            directory: resolvedOutputDirectory,
            extension: "mov"
        )
        try await mergeVideoSegments(recordingWebcamSegments, outputURL: mergedURL)
        for segment in recordingWebcamSegments {
            try? FileManager.default.removeItem(at: segment)
        }
        return mergedURL
    }

    private func closeActiveSegmentTiming() {
        guard let currentSegmentStartUptime else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = max(0, now - currentSegmentStartUptime)
        accumulatedRecordingDurationBeforeSegment += elapsed
        self.currentSegmentStartUptime = nil
    }

    private func startRecordingClickMonitoring() {
        stopRecordingClickMonitoring()
        guard recordingClickEffectsEnabled else { return }

        recordingClickGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.recordRecordingClick(event)
            }
        }
        recordingClickLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.recordRecordingClick(event)
            }
            return event
        }
    }

    private func stopRecordingClickMonitoring() {
        if let recordingClickGlobalMonitor {
            NSEvent.removeMonitor(recordingClickGlobalMonitor)
            self.recordingClickGlobalMonitor = nil
        }
        if let recordingClickLocalMonitor {
            NSEvent.removeMonitor(recordingClickLocalMonitor)
            self.recordingClickLocalMonitor = nil
        }
    }

    private func recordRecordingClick(_ event: NSEvent) {
        guard isRecording, !isRecordingPaused, recordingClickEffectsEnabled else { return }
        if event.modifierFlags.contains(.option) {
            return
        }
        guard let normalizedPoint = normalizedPointInRecordingWindow(from: NSEvent.mouseLocation) else { return }

        let location = NSEvent.mouseLocation
        let timestamp = currentRecordingTimestamp()
        recordingClickEvents.append(
            RecordingClickEvent(
                timestamp: timestamp,
                normalizedX: normalizedPoint.x,
                normalizedY: normalizedPoint.y
            )
        )
        RecordingClickOverlay.showRipple(at: location)
    }

    private func startRecordingDrawMonitoring() {
        stopRecordingDrawMonitoring()
        guard recordingDrawEffectsEnabled else { return }

        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        recordingDrawGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor in
                self?.recordRecordingDrawEvent(event)
            }
        }
        recordingDrawLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor in
                self?.recordRecordingDrawEvent(event)
            }
            return event
        }
    }

    private func stopRecordingDrawMonitoring() {
        if let recordingDrawGlobalMonitor {
            NSEvent.removeMonitor(recordingDrawGlobalMonitor)
            self.recordingDrawGlobalMonitor = nil
        }
        if let recordingDrawLocalMonitor {
            NSEvent.removeMonitor(recordingDrawLocalMonitor)
            self.recordingDrawLocalMonitor = nil
        }
        isRecordingDrawModeActive = false
    }

    private func recordRecordingDrawEvent(_ event: NSEvent) {
        guard isRecording, !isRecordingPaused, recordingDrawEffectsEnabled else { return }
        let isDrawIntent = event.modifierFlags.contains(.option)
        let location = NSEvent.mouseLocation

        switch event.type {
        case .leftMouseDown:
            guard isDrawIntent,
                  let normalized = normalizedPointInRecordingWindow(from: location) else { return }
            isRecordingDrawModeActive = true
            recordingActiveDrawStroke = RecordingDrawStroke(
                points: [
                    RecordingDrawPoint(
                        timestamp: currentRecordingTimestamp(),
                        normalizedX: normalized.x,
                        normalizedY: normalized.y
                    )
                ]
            )
            refreshRecordingDrawOverlay()

        case .leftMouseDragged:
            guard isDrawIntent else { return }
            guard var activeStroke = recordingActiveDrawStroke,
                  let normalized = normalizedPointInRecordingWindow(from: location) else { return }

            if let last = activeStroke.points.last {
                let dx = abs(last.normalizedX - normalized.x)
                let dy = abs(last.normalizedY - normalized.y)
                if dx < 0.0015, dy < 0.0015 {
                    return
                }
            }

            activeStroke.points.append(
                RecordingDrawPoint(
                    timestamp: currentRecordingTimestamp(),
                    normalizedX: normalized.x,
                    normalizedY: normalized.y
                )
            )
            recordingActiveDrawStroke = activeStroke
            refreshRecordingDrawOverlay()

        case .leftMouseUp:
            finalizeActiveDrawStrokeIfNeeded()
            isRecordingDrawModeActive = false

        default:
            break
        }
    }

    private func finalizeActiveDrawStrokeIfNeeded() {
        guard var activeStroke = recordingActiveDrawStroke else { return }
        recordingActiveDrawStroke = nil
        isRecordingDrawModeActive = false
        if activeStroke.points.count < 2 {
            refreshRecordingDrawOverlay()
            return
        }
        if let last = activeStroke.points.last {
            activeStroke.points[activeStroke.points.count - 1] = RecordingDrawPoint(
                timestamp: currentRecordingTimestamp(),
                normalizedX: last.normalizedX,
                normalizedY: last.normalizedY
            )
        }
        recordingDrawStrokes.append(activeStroke)
        refreshRecordingDrawOverlay()
    }

    private func refreshRecordingDrawOverlay() {
        guard recordingDrawEffectsEnabled,
              let windowFrame = currentRecordingWindowFrame() else {
            RecordingDrawOverlay.hide()
            return
        }
        let width = max(windowFrame.width, 1)
        let height = max(windowFrame.height, 1)

        let completed: [[CGPoint]] = recordingDrawStrokes.map { stroke in
            stroke.points.map { point in
                CGPoint(x: point.normalizedX * width, y: point.normalizedY * height)
            }
        }
        let active: [CGPoint] = recordingActiveDrawStroke?.points.map { point in
            CGPoint(x: point.normalizedX * width, y: point.normalizedY * height)
        } ?? []

        RecordingDrawOverlay.update(
            strokes: completed,
            activeStroke: active,
            lineWidth: CGFloat(recordingDrawLineWidth)
        )
    }

    private func normalizedPointInRecordingWindow(from location: CGPoint) -> (x: Double, y: Double)? {
        guard let windowFrame = currentRecordingWindowFrame(), windowFrame.width > 1, windowFrame.height > 1 else {
            return nil
        }
        let normalizedX = Double((location.x - windowFrame.minX) / windowFrame.width)
        let normalizedY = Double((location.y - windowFrame.minY) / windowFrame.height)
        guard (0...1).contains(normalizedX), (0...1).contains(normalizedY) else {
            return nil
        }
        return (normalizedX, normalizedY)
    }

    private func currentRecordingTimestamp() -> TimeInterval {
        let segmentOffset: TimeInterval
        if let currentSegmentStartUptime {
            segmentOffset = max(0, ProcessInfo.processInfo.systemUptime - currentSegmentStartUptime)
        } else {
            segmentOffset = 0
        }
        return accumulatedRecordingDurationBeforeSegment + segmentOffset
    }

    private func startStepClickMonitoring() {
        stopStepClickMonitoring()

        stepClickGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.recordStepClick(event)
            }
        }

        stepClickLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.recordStepClick(event)
            }
            return event
        }
    }

    private func stopStepClickMonitoring() {
        if let stepClickGlobalMonitor {
            NSEvent.removeMonitor(stepClickGlobalMonitor)
            self.stepClickGlobalMonitor = nil
        }
        if let stepClickLocalMonitor {
            NSEvent.removeMonitor(stepClickLocalMonitor)
            self.stepClickLocalMonitor = nil
        }
    }

    private func recordStepClick(_ event: NSEvent) {
        guard let session = activeStepCaptureSession else { return }
        let nextStep = session.events.count + 1
        let location = NSEvent.mouseLocation
        session.addEvent(
            location: location,
            title: "Step \(nextStep): Click",
            note: "Clicked at (\(Int(location.x)), \(Int(location.y)))"
        )
    }

    private func resolveRecordingMicrophonePreference() async -> Bool? {
        guard captureMicrophone else { return false }
        let status = Permissions.microphonePermissionStatus()
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            if await Permissions.requestMicrophonePermission() {
                return true
            }
        default:
            break
        }

        let alert = NSAlert()
        alert.messageText = "Microphone Permission Required"
        alert.informativeText = """
        Snippy cannot capture microphone audio until permission is granted in System Settings > Privacy & Security > Microphone.
        """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Continue Without Microphone")
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        let response = alert.runModal()
        if response == .alertSecondButtonReturn {
            Permissions.openPrivacySettings(for: .microphone)
            return nil
        }
        if response == .alertThirdButtonReturn {
            return nil
        }
        return false
    }

    private func resolveRecordingWebcamOverlayPreference() async -> Bool {
        guard recordingWebcamOverlayEnabled else { return false }

        let status = Permissions.cameraPermissionStatus()
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            if await Permissions.requestCameraPermission() {
                return true
            }
        default:
            break
        }

        let alert = NSAlert()
        alert.messageText = "Camera Permission Required"
        alert.informativeText = """
        Webcam overlay needs camera permission in System Settings > Privacy & Security > Camera.
        """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Continue Without Webcam")
        alert.addButton(withTitle: "Open Settings")
        let response = alert.runModal()
        if response == .alertSecondButtonReturn {
            Permissions.openPrivacySettings(for: .camera)
        }
        return false
    }

    private func recoverLatestRecordingOutput() -> URL? {
        if let fileURL = videoRecorder.currentOutputURL,
           FileManager.default.fileExists(atPath: fileURL.path) {
            return fileURL
        }
        if let segment = recordingSegments.last,
           FileManager.default.fileExists(atPath: segment.path) {
            return segment
        }
        return nil
    }

    private func removeRecordingSegmentsFromDisk() {
        for segment in recordingSegments {
            try? FileManager.default.removeItem(at: segment)
        }
        for segment in recordingWebcamSegments {
            try? FileManager.default.removeItem(at: segment)
        }
    }

    private func hydrateRecentCapturesFromLibrary() {
        guard recentCaptures.isEmpty else { return }
        let mapped = libraryStore.records.prefix(10).map { record in
            CaptureResult(
                image: nil,
                mode: record.mode,
                fileURL: record.filePath.map { URL(fileURLWithPath: $0) },
                extractedText: nil,
                timestamp: record.createdAt
            )
        }
        recentCaptures = mapped
        lastCapture = mapped.first
    }

    private func latestVideoURL() -> URL? {
        if let recent = recentCaptures.first(where: { $0.mode == .video })?.fileURL {
            return recent
        }
        guard let path = libraryStore.records.first(where: { $0.mode == .video })?.filePath else {
            return nil
        }
        return URL(fileURLWithPath: path)
    }

    private func confirmRecordingCancellation() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Cancel Recording?"
        alert.informativeText = "Current recording segments will be discarded."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Discard")
        alert.addButton(withTitle: "Keep Recording")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func promptTrimRange(totalDuration: Double) -> (start: Double, end: Double)? {
        let alert = NSAlert()
        alert.messageText = "Trim Last Video"
        alert.informativeText = "Enter start and end times in seconds (0 - \(String(format: "%.2f", totalDuration)))."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Trim")
        alert.addButton(withTitle: "Cancel")

        let accessory = NSStackView()
        accessory.orientation = .vertical
        accessory.spacing = 6

        let startField = NSTextField(string: "0")
        let endField = NSTextField(string: String(format: "%.2f", totalDuration))
        startField.placeholderString = "Start seconds"
        endField.placeholderString = "End seconds"

        let startRow = NSStackView(views: [NSTextField(labelWithString: "Start"), startField])
        startRow.orientation = .horizontal
        startRow.spacing = 8

        let endRow = NSStackView(views: [NSTextField(labelWithString: "End"), endField])
        endRow.orientation = .horizontal
        endRow.spacing = 8

        accessory.addArrangedSubview(startRow)
        accessory.addArrangedSubview(endRow)
        alert.accessoryView = accessory

        guard alert.runModal() == .alertFirstButtonReturn else { return nil }

        let start = Double(startField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        let end = Double(endField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? totalDuration

        let boundedStart = max(0, min(start, totalDuration))
        let boundedEnd = max(boundedStart + 0.1, min(end, totalDuration))
        guard boundedEnd - boundedStart >= 0.1 else {
            presentErrorAlert(message: "Trim range is too small. Use at least 0.1 seconds.", offersSettingsShortcut: false)
            return nil
        }
        return (boundedStart, boundedEnd)
    }

    private var stepTemplateLayout: TemplateLayout {
        TemplateLayout(rawValue: stepTemplateLayoutRawValue) ?? .process
    }
}

// MARK: - Models

enum CaptureMode: String {
    case fullScreen, window, region, scrolling, video, ocr

    var displayName: String {
        switch self {
        case .fullScreen: return "Full Screen"
        case .window: return "Window"
        case .region: return "Region"
        case .scrolling: return "Scrolling"
        case .video: return "Video"
        case .ocr: return "OCR"
        }
    }
}

enum ImageFormat: String, CaseIterable {
    case png, jpg

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .jpg: return "jpg"
        }
    }

    var utType: String {
        switch self {
        case .png: return "public.png"
        case .jpg: return "public.jpeg"
        }
    }
}

enum VideoCodec: String, CaseIterable {
    case h264, h265

    var displayName: String {
        switch self {
        case .h264: return "H.264"
        case .h265: return "H.265 (HEVC)"
        }
    }
}

struct CaptureResult: Identifiable {
    let id = UUID()
    let image: CGImage?
    let mode: CaptureMode
    var fileURL: URL?
    var extractedText: String?
    let timestamp: Date

    var thumbnail: NSImage? {
        guard let image else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: 80, height: 60))
    }

    var title: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return "\(mode.rawValue.capitalized) — \(formatter.string(from: timestamp))"
    }
}
