import AppKit
import Foundation

struct CaptureRecord: Identifiable, Codable {
    var id: UUID
    var filePath: String?
    var projectPath: String?
    var tags: [String]
    var sourceApp: String?
    var createdAt: Date
    var modeRawValue: String
    var isFavorite: Bool

    var mode: CaptureMode {
        CaptureMode(rawValue: modeRawValue) ?? .region
    }
}

enum CaptureLibraryModeFilter: String, CaseIterable, Identifiable {
    case all
    case images
    case videos
    case ocr
    case scrolling

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return "All"
        case .images: return "Images"
        case .videos: return "Videos"
        case .ocr: return "OCR"
        case .scrolling: return "Scrolling"
        }
    }
}

enum CaptureLibraryDateFilter: String, CaseIterable, Identifiable {
    case anyTime
    case last24Hours
    case last7Days
    case last30Days

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .anyTime: return "Any Time"
        case .last24Hours: return "24h"
        case .last7Days: return "7d"
        case .last30Days: return "30d"
        }
    }
}

@MainActor
final class CaptureLibraryStore: ObservableObject {
    static let shared = CaptureLibraryStore()

    @Published private(set) var records: [CaptureRecord] = []
    @Published var searchText: String = ""
    @Published var favoritesOnly = false
    @Published var modeFilter: CaptureLibraryModeFilter = .all
    @Published var dateFilter: CaptureLibraryDateFilter = .anyTime
    @Published var selectedTag: String?

    private let libraryURL: URL

    init(libraryURL: URL? = nil) {
        if let libraryURL {
            self.libraryURL = libraryURL
            try? FileManager.default.createDirectory(
                at: libraryURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let dir = appSupport.appendingPathComponent("Snippy", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.libraryURL = dir.appendingPathComponent("library.json")
        }
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: libraryURL),
              let decoded = try? JSONDecoder().decode([CaptureRecord].self, from: data) else {
            records = []
            return
        }
        records = decoded.sorted { $0.createdAt > $1.createdAt }
    }

    func recordCapture(result: CaptureResult) {
        let record = CaptureRecord(
            id: result.id,
            filePath: result.fileURL?.path,
            projectPath: nil,
            tags: [],
            sourceApp: NSWorkspace.shared.frontmostApplication?.localizedName,
            createdAt: result.timestamp,
            modeRawValue: result.mode.rawValue,
            isFavorite: false
        )
        records.removeAll { $0.id == record.id }
        records.insert(record, at: 0)
        persist()
    }

    func updateRecord(_ record: CaptureRecord) {
        guard let index = records.firstIndex(where: { $0.id == record.id }) else { return }
        records[index] = record
        persist()
    }

    func removeRecord(id: UUID) {
        records.removeAll { $0.id == id }
        persist()
    }

    func toggleFavorite(id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].isFavorite.toggle()
        persist()
    }

    func addTag(_ tag: String, to id: UUID) {
        let normalized = normalizedTag(tag)
        guard !normalized.isEmpty else { return }
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        if !records[index].tags.contains(normalized) {
            records[index].tags.append(normalized)
            records[index].tags.sort()
            persist()
        }
    }

    func removeTag(_ tag: String, from id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        persist()
    }

    var availableTags: [String] {
        let all = records.flatMap(\.tags)
        return Array(Set(all)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    var filteredRecords: [CaptureRecord] {
        records.filter { record in
            if !matchesDateFilter(record: record) {
                return false
            }
            if favoritesOnly, !record.isFavorite {
                return false
            }
            if let selectedTag, !selectedTag.isEmpty, !record.tags.contains(where: { $0.caseInsensitiveCompare(selectedTag) == .orderedSame }) {
                return false
            }

            switch modeFilter {
            case .all:
                break
            case .images:
                if record.mode == .video || record.mode == .ocr {
                    return false
                }
            case .videos:
                if record.mode != .video {
                    return false
                }
            case .ocr:
                if record.mode != .ocr {
                    return false
                }
            case .scrolling:
                if record.mode != .scrolling {
                    return false
                }
            }

            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }

            let haystack = [
                record.filePath ?? "",
                record.sourceApp ?? "",
                record.mode.displayName,
                record.tags.joined(separator: " ")
            ].joined(separator: " ").lowercased()
            return haystack.contains(searchText.lowercased())
        }
    }

    func persist() {
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: libraryURL, options: .atomic)
        }
    }

    func replaceAllRecords(_ newRecords: [CaptureRecord], persistToDisk: Bool = true) {
        records = newRecords.sorted { $0.createdAt > $1.createdAt }
        if persistToDisk {
            persist()
        }
    }

    private func normalizedTag(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "#", with: "")
    }

    private func matchesDateFilter(record: CaptureRecord) -> Bool {
        switch dateFilter {
        case .anyTime:
            return true
        case .last24Hours:
            return record.createdAt >= Date().addingTimeInterval(-24 * 60 * 60)
        case .last7Days:
            return record.createdAt >= Date().addingTimeInterval(-7 * 24 * 60 * 60)
        case .last30Days:
            return record.createdAt >= Date().addingTimeInterval(-30 * 24 * 60 * 60)
        }
    }
}
