import AppKit
@preconcurrency import ScreenCaptureKit
import SwiftUI

enum WindowPickerPurpose {
    case captureImage
    case recordVideo

    var panelTitle: String {
        switch self {
        case .captureImage:
            return "Select Capture Window"
        case .recordVideo:
            return "Select Recording Window"
        }
    }

    var actionTitle: String {
        switch self {
        case .captureImage:
            return "Capture Selected Window"
        case .recordVideo:
            return "Record Selected Window"
        }
    }

    var subtitle: String {
        switch self {
        case .captureImage:
            return "Choose which app window to screenshot."
        case .recordVideo:
            return "Choose which app window to record."
        }
    }
}

@MainActor
final class WindowPicker {
    private static var pickerWindow: NSWindow?

    @MainActor
    static func show(
        purpose: WindowPickerPurpose = .captureImage,
        completion: @escaping (SCWindow?) -> Void
    ) {
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(
                    true,
                    onScreenWindowsOnly: true
                )
                let thisBundleID = Bundle.main.bundleIdentifier

                let windows = content.windows.filter { window in
                    guard window.frame.width > 50 && window.frame.height > 50 else { return false }
                    if let thisBundleID,
                       window.owningApplication?.bundleIdentifier == thisBundleID {
                        return false
                    }
                    return window.isOnScreen
                }.sorted { lhs, rhs in
                    let lhsApp = lhs.owningApplication?.applicationName ?? ""
                    let rhsApp = rhs.owningApplication?.applicationName ?? ""
                    if lhsApp != rhsApp {
                        return lhsApp.localizedCaseInsensitiveCompare(rhsApp) == .orderedAscending
                    }

                    let lhsTitle = lhs.title ?? ""
                    let rhsTitle = rhs.title ?? ""
                    return lhsTitle.localizedCaseInsensitiveCompare(rhsTitle) == .orderedAscending
                }

                if windows.isEmpty {
                    completion(nil)
                    return
                }

                let view = WindowPickerView(
                    windows: windows,
                    purpose: purpose
                ) { selected in
                    pickerWindow?.close()
                    pickerWindow = nil
                    completion(selected)
                }

                let hostingView = NSHostingView(rootView: view)
                let window = NSPanel(
                    contentRect: NSRect(x: 0, y: 0, width: 560, height: 600),
                    styleMask: [.titled, .closable, .resizable, .utilityWindow],
                    backing: .buffered,
                    defer: false
                )
                window.title = purpose.panelTitle
                window.contentView = hostingView
                window.center()
                window.level = .modalPanel
                window.isReleasedWhenClosed = false
                window.hidesOnDeactivate = false
                window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()

                pickerWindow = window
            } catch {
                print("Failed to get shareable content: \(error)")
                completion(nil)
            }
        }
    }
}

// MARK: - Picker View

struct WindowPickerView: View {
    let windows: [SCWindow]
    let purpose: WindowPickerPurpose
    let onSelect: (SCWindow?) -> Void

    @State private var selectedID: CGWindowID?
    @State private var hoveredID: CGWindowID?
    @State private var searchText = ""

    private var filteredWindows: [SCWindow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return windows }
        let lowercaseQuery = query.lowercased()
        return windows.filter { window in
            let title = (window.title ?? "").lowercased()
            let app = (window.owningApplication?.applicationName ?? "").lowercased()
            return title.contains(lowercaseQuery) || app.contains(lowercaseQuery)
        }
    }

    private var selectedWindow: SCWindow? {
        guard let selectedID else { return nil }
        return windows.first(where: { $0.windowID == selectedID })
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(purpose.panelTitle)
                    .font(.headline)
                Text(purpose.subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search windows or apps", text: $searchText)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(8)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            Divider()

            if filteredWindows.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "macwindow.badge.questionmark")
                        .font(.system(size: 28))
                        .foregroundColor(.secondary)
                    Text("No windows matched your search.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredWindows, id: \.windowID) { window in
                            WindowRow(
                                window: window,
                                isHovered: hoveredID == window.windowID,
                                isSelected: selectedID == window.windowID
                            )
                            .onTapGesture {
                                selectedID = window.windowID
                            }
                            .onTapGesture(count: 2) {
                                selectedID = window.windowID
                                confirmSelection()
                            }
                            .onHover { isHovered in
                                hoveredID = isHovered ? window.windowID : nil
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
            }

            Divider()

            HStack {
                Text("\(filteredWindows.count) window\(filteredWindows.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button("Cancel") {
                    onSelect(nil)
                }
                .keyboardShortcut(.cancelAction)

                Button(purpose.actionTitle) {
                    confirmSelection()
                }
                .disabled(selectedWindow == nil)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(minWidth: 420, minHeight: 380)
        .onAppear {
            if selectedID == nil {
                selectedID = windows.first?.windowID
            }
        }
    }

    private func confirmSelection() {
        onSelect(selectedWindow)
    }
}

private struct WindowRow: View {
    let window: SCWindow
    let isHovered: Bool
    let isSelected: Bool

    private var appName: String {
        window.owningApplication?.applicationName ?? "Unknown App"
    }

    private var windowTitle: String {
        let raw = window.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? "Untitled Window" : raw
    }

    var body: some View {
        HStack(spacing: 12) {
            if let app = window.owningApplication,
               let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleIdentifier) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
                    .resizable()
                    .frame(width: 30, height: 30)
            } else {
                Image(systemName: "macwindow")
                    .resizable()
                    .frame(width: 26, height: 22)
                    .foregroundColor(.secondary)
                    .frame(width: 30, height: 30)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(windowTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(appName)
                    Text("•")
                    Text("\(Int(window.frame.width))×\(Int(window.frame.height))")
                        .font(.system(size: 11, design: .monospaced))
                }
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .lineLimit(1)
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.accentColor)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(backgroundColor)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(borderColor, lineWidth: 1)
        )
        .cornerRadius(10)
    }

    private var backgroundColor: Color {
        if isSelected {
            return Color.accentColor.opacity(0.12)
        }
        if isHovered {
            return Color.accentColor.opacity(0.06)
        }
        return Color(nsColor: .textBackgroundColor)
    }

    private var borderColor: Color {
        if isSelected {
            return Color.accentColor.opacity(0.55)
        }
        if isHovered {
            return Color.accentColor.opacity(0.25)
        }
        return Color.secondary.opacity(0.15)
    }
}
