import Carbon.HIToolbox
import Foundation

enum CaptureActionMode: String, CaseIterable, Codable, Identifiable {
    case region
    case fullScreen
    case window
    case scrolling
    case recordingToggle
    case ocr

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .region: return "Region Screenshot"
        case .fullScreen: return "Full Screen"
        case .window: return "Window Capture"
        case .scrolling: return "Scrolling Capture"
        case .recordingToggle: return "Record Video"
        case .ocr: return "OCR Text Grab"
        }
    }
}

struct HotkeyCombo: Codable, Hashable {
    var keyCode: Int64
    var command: Bool = true
    var shift: Bool = true
    var option: Bool = false
    var control: Bool = false

    var displayString: String {
        var parts: [String] = []
        if control { parts.append("⌃") }
        if option { parts.append("⌥") }
        if shift { parts.append("⇧") }
        if command { parts.append("⌘") }
        parts.append(Self.label(for: keyCode))
        return parts.joined()
    }

    static func label(for keyCode: Int64) -> String {
        switch keyCode {
        case Int64(kVK_ANSI_0): return "0"
        case Int64(kVK_ANSI_1): return "1"
        case Int64(kVK_ANSI_2): return "2"
        case Int64(kVK_ANSI_3): return "3"
        case Int64(kVK_ANSI_4): return "4"
        case Int64(kVK_ANSI_5): return "5"
        case Int64(kVK_ANSI_6): return "6"
        case Int64(kVK_ANSI_7): return "7"
        case Int64(kVK_ANSI_8): return "8"
        case Int64(kVK_ANSI_9): return "9"
        case Int64(kVK_ANSI_A): return "A"
        case Int64(kVK_ANSI_B): return "B"
        case Int64(kVK_ANSI_C): return "C"
        case Int64(kVK_ANSI_D): return "D"
        case Int64(kVK_ANSI_E): return "E"
        case Int64(kVK_ANSI_F): return "F"
        case Int64(kVK_ANSI_G): return "G"
        case Int64(kVK_ANSI_H): return "H"
        case Int64(kVK_ANSI_I): return "I"
        case Int64(kVK_ANSI_J): return "J"
        case Int64(kVK_ANSI_K): return "K"
        case Int64(kVK_ANSI_L): return "L"
        case Int64(kVK_ANSI_M): return "M"
        case Int64(kVK_ANSI_N): return "N"
        case Int64(kVK_ANSI_O): return "O"
        case Int64(kVK_ANSI_P): return "P"
        case Int64(kVK_ANSI_Q): return "Q"
        case Int64(kVK_ANSI_R): return "R"
        case Int64(kVK_ANSI_S): return "S"
        case Int64(kVK_ANSI_T): return "T"
        case Int64(kVK_ANSI_U): return "U"
        case Int64(kVK_ANSI_V): return "V"
        case Int64(kVK_ANSI_W): return "W"
        case Int64(kVK_ANSI_X): return "X"
        case Int64(kVK_ANSI_Y): return "Y"
        case Int64(kVK_ANSI_Z): return "Z"
        default: return "?"
        }
    }

    static var selectableKeyCodes: [Int64] {
        [
            Int64(kVK_ANSI_1), Int64(kVK_ANSI_2), Int64(kVK_ANSI_3), Int64(kVK_ANSI_4), Int64(kVK_ANSI_5),
            Int64(kVK_ANSI_6), Int64(kVK_ANSI_7), Int64(kVK_ANSI_8), Int64(kVK_ANSI_9), Int64(kVK_ANSI_0),
            Int64(kVK_ANSI_A), Int64(kVK_ANSI_B), Int64(kVK_ANSI_C), Int64(kVK_ANSI_D), Int64(kVK_ANSI_E),
            Int64(kVK_ANSI_F), Int64(kVK_ANSI_G), Int64(kVK_ANSI_H), Int64(kVK_ANSI_I), Int64(kVK_ANSI_J),
            Int64(kVK_ANSI_K), Int64(kVK_ANSI_L), Int64(kVK_ANSI_M), Int64(kVK_ANSI_N), Int64(kVK_ANSI_O),
            Int64(kVK_ANSI_P), Int64(kVK_ANSI_Q), Int64(kVK_ANSI_R), Int64(kVK_ANSI_S), Int64(kVK_ANSI_T),
            Int64(kVK_ANSI_U), Int64(kVK_ANSI_V), Int64(kVK_ANSI_W), Int64(kVK_ANSI_X), Int64(kVK_ANSI_Y),
            Int64(kVK_ANSI_Z)
        ]
    }
}

struct CapturePreset: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var mode: CaptureActionMode
    var hotkey: HotkeyCombo
    var includeCursor: Bool
    var countdownSeconds: Int
    var postActionOpenEditor: Bool

    static func `default`() -> [CapturePreset] {
        [
            CapturePreset(
                id: UUID(),
                name: "Region",
                mode: .region,
                hotkey: HotkeyCombo(keyCode: Int64(kVK_ANSI_2)),
                includeCursor: true,
                countdownSeconds: 0,
                postActionOpenEditor: true
            ),
            CapturePreset(
                id: UUID(),
                name: "Full Screen",
                mode: .fullScreen,
                hotkey: HotkeyCombo(keyCode: Int64(kVK_ANSI_3)),
                includeCursor: true,
                countdownSeconds: 0,
                postActionOpenEditor: true
            ),
            CapturePreset(
                id: UUID(),
                name: "Window",
                mode: .window,
                hotkey: HotkeyCombo(keyCode: Int64(kVK_ANSI_4)),
                includeCursor: true,
                countdownSeconds: 0,
                postActionOpenEditor: true
            ),
            CapturePreset(
                id: UUID(),
                name: "Scrolling",
                mode: .scrolling,
                hotkey: HotkeyCombo(keyCode: Int64(kVK_ANSI_6)),
                includeCursor: true,
                countdownSeconds: 0,
                postActionOpenEditor: true
            ),
            CapturePreset(
                id: UUID(),
                name: "Recording",
                mode: .recordingToggle,
                hotkey: HotkeyCombo(keyCode: Int64(kVK_ANSI_7)),
                includeCursor: true,
                countdownSeconds: 3,
                postActionOpenEditor: false
            ),
            CapturePreset(
                id: UUID(),
                name: "OCR",
                mode: .ocr,
                hotkey: HotkeyCombo(keyCode: Int64(kVK_ANSI_8)),
                includeCursor: false,
                countdownSeconds: 0,
                postActionOpenEditor: false
            )
        ]
    }
}

@MainActor
final class CapturePresetStore: ObservableObject {
    static let shared = CapturePresetStore()

    @Published private(set) var presets: [CapturePreset] = []
    private let defaults: UserDefaults
    private let defaultsKey: String

    init(
        userDefaults: UserDefaults = .standard,
        defaultsKey: String = "snippy.capture.presets.v1"
    ) {
        defaults = userDefaults
        self.defaultsKey = defaultsKey
        load()
    }

    func load() {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode([CapturePreset].self, from: data),
              !decoded.isEmpty else {
            presets = CapturePreset.default()
            persist()
            return
        }
        presets = decoded
    }

    func persist() {
        if let data = try? JSONEncoder().encode(presets) {
            defaults.set(data, forKey: defaultsKey)
        }
    }

    func presetForKeyEvent(keyCode: Int64, flags: CGEventFlags) -> CapturePreset? {
        presets.first { preset in
            guard preset.hotkey.keyCode == keyCode else { return false }
            guard preset.hotkey.command == flags.contains(.maskCommand) else { return false }
            guard preset.hotkey.shift == flags.contains(.maskShift) else { return false }
            guard preset.hotkey.option == flags.contains(.maskAlternate) else { return false }
            guard preset.hotkey.control == flags.contains(.maskControl) else { return false }
            return true
        }
    }

    func addPreset() {
        let usedCombos = Set(presets.map(\.hotkey))
        let candidateKeyCodes: [Int64] = [
            Int64(kVK_ANSI_9), Int64(kVK_ANSI_5), Int64(kVK_ANSI_1), Int64(kVK_ANSI_0)
        ]
        let chosenKey = candidateKeyCodes.first {
            !usedCombos.contains(HotkeyCombo(keyCode: $0))
        } ?? Int64(kVK_ANSI_9)

        presets.append(
            CapturePreset(
                id: UUID(),
                name: "New Preset",
                mode: .region,
                hotkey: HotkeyCombo(keyCode: chosenKey),
                includeCursor: true,
                countdownSeconds: 0,
                postActionOpenEditor: true
            )
        )
        persist()
    }

    @discardableResult
    func updatePreset(_ preset: CapturePreset) -> Bool {
        guard let index = presets.firstIndex(where: { $0.id == preset.id }) else { return false }
        let hasConflict = presets.contains { $0.id != preset.id && $0.hotkey == preset.hotkey }
        if hasConflict {
            return false
        }
        presets[index] = preset
        persist()
        return true
    }

    func deletePreset(id: UUID) {
        presets.removeAll { $0.id == id }
        persist()
    }

    func hotkeyConflicts(for presetID: UUID) -> Bool {
        guard let preset = presets.first(where: { $0.id == presetID }) else { return false }
        return presets.contains {
            $0.id != presetID && $0.hotkey == preset.hotkey
        }
    }
}
