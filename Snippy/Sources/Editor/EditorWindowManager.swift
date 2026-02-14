import AppKit
import SwiftUI

@MainActor
final class EditorWindowManager {
    static let shared = EditorWindowManager()
    private var controllers: [UUID: NSWindowController] = [:]

    func openEditor(image: CGImage, mode: CaptureMode) {
        let store = EditorStore(image: image, sourceMode: mode)
        let controller = makeWindowController(store: store)
        controllers[store.document.id] = controller
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func openProject(at url: URL) {
        do {
            let store = try EditorStore.makeStore(fromProjectURL: url)
            let controller = makeWindowController(store: store)
            controllers[store.document.id] = controller
            controller.showWindow(nil)
            controller.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Failed to Open Project"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.runModal()
        }
    }

    private func makeWindowController(store: EditorStore) -> NSWindowController {
        let view = EditorWindowView(store: store)
        let hosting = NSHostingView(rootView: view)
        let documentID = store.document.id

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Snippy Editor"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentView = hosting

        let controller = NSWindowController(window: window)
        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.controllers.removeValue(forKey: documentID)
            }
        }
        return controller
    }
}
