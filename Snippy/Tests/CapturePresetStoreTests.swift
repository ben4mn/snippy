import Carbon.HIToolbox
import CoreGraphics
import Foundation
import XCTest
@testable import Snippy

@MainActor
final class CapturePresetStoreTests: XCTestCase {
    func testUpdatePresetRejectsConflictingHotkey() {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        var second = store.presets[1]
        second.hotkey = store.presets[0].hotkey

        XCTAssertFalse(store.updatePreset(second))
        XCTAssertNotEqual(store.presets[1].hotkey, store.presets[0].hotkey)
    }

    func testPresetForKeyEventRequiresExactModifiers() {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let preset = store.presets[0]
        let exactFlags: CGEventFlags = [.maskCommand, .maskShift]
        let withExtraOption: CGEventFlags = [.maskCommand, .maskShift, .maskAlternate]

        XCTAssertEqual(
            store.presetForKeyEvent(keyCode: preset.hotkey.keyCode, flags: exactFlags)?.id,
            preset.id
        )
        XCTAssertNil(
            store.presetForKeyEvent(keyCode: preset.hotkey.keyCode, flags: withExtraOption)
        )
    }

    func testAddPresetSelectsUnusedSuggestedHotkeysInOrder() {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        store.addPreset()
        store.addPreset()

        let firstAdded = store.presets[store.presets.count - 2]
        let secondAdded = store.presets[store.presets.count - 1]

        XCTAssertEqual(firstAdded.hotkey.keyCode, Int64(kVK_ANSI_9))
        XCTAssertEqual(secondAdded.hotkey.keyCode, Int64(kVK_ANSI_5))
    }

    private func makeStore() -> (CapturePresetStore, UserDefaults, String) {
        let suite = "snippy.tests.capture-presets.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = CapturePresetStore(
            userDefaults: defaults,
            defaultsKey: "snippy.capture.presets.tests"
        )
        return (store, defaults, suite)
    }
}
