import AppKit
import Carbon.HIToolbox
import Combine

@MainActor
final class HotkeyManager: ObservableObject {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let presetStore = CapturePresetStore.shared

    private static var shared: HotkeyManager?

    init() {
        HotkeyManager.shared = self
        setupEventTap()
    }

    // MARK: - Event Tap Setup

    private func setupEventTap() {
        guard eventTap == nil else { return }

        guard Permissions.hasAccessibilityPermission() else {
            return
        }

        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: HotkeyManager.eventTapCallback,
            userInfo: nil
        ) else {
            print("Failed to create event tap. Check accessibility permissions.")
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func retrySetupIfNeeded() {
        setupEventTap()
    }

    func tearDown() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    // MARK: - Callback

    private static let eventTapCallback: CGEventTapCallBack = { proxy, type, event, refcon in
        // Re-enable tap if it gets disabled
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = HotkeyManager.shared?.eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        // Ignore key-repeat events so a held shortcut doesn't retrigger captures in a loop.
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 1 {
            return Unmanaged.passUnretained(event)
        }

        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

        if let preset = HotkeyManager.shared?.presetStore.presetForKeyEvent(keyCode: keyCode, flags: flags) {
            Task { @MainActor in
                await AppStateHolder.shared?.runPreset(preset)
            }
            return nil
        }

        return Unmanaged.passUnretained(event)
    }
}

// Global holder so hotkey callbacks can reach AppState
@MainActor
final class AppStateHolder {
    static var shared: AppState?
}
