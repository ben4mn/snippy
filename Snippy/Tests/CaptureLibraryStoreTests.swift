import Foundation
import XCTest
@testable import Snippy

@MainActor
final class CaptureLibraryStoreTests: XCTestCase {
    func testFilteringByModeFavoriteTagAndSearch() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("snippy-library-tests-\(UUID().uuidString)")
            .appendingPathComponent("library.json")

        let store = CaptureLibraryStore(libraryURL: tempURL)
        let now = Date()
        let records = [
            CaptureRecord(
                id: UUID(),
                filePath: "/tmp/a.png",
                projectPath: nil,
                tags: ["doc"],
                sourceApp: "Safari",
                createdAt: now,
                modeRawValue: CaptureMode.region.rawValue,
                isFavorite: true
            ),
            CaptureRecord(
                id: UUID(),
                filePath: "/tmp/b.mp4",
                projectPath: nil,
                tags: ["video"],
                sourceApp: "Keynote",
                createdAt: now.addingTimeInterval(-2 * 24 * 60 * 60),
                modeRawValue: CaptureMode.video.rawValue,
                isFavorite: false
            ),
            CaptureRecord(
                id: UUID(),
                filePath: "/tmp/c.png",
                projectPath: nil,
                tags: ["ocr"],
                sourceApp: "Notes",
                createdAt: now.addingTimeInterval(-8 * 24 * 60 * 60),
                modeRawValue: CaptureMode.ocr.rawValue,
                isFavorite: false
            )
        ]
        store.replaceAllRecords(records, persistToDisk: false)

        store.modeFilter = .videos
        XCTAssertEqual(store.filteredRecords.count, 1)
        XCTAssertEqual(store.filteredRecords.first?.mode, .video)

        store.modeFilter = .all
        store.favoritesOnly = true
        XCTAssertEqual(store.filteredRecords.count, 1)
        XCTAssertEqual(store.filteredRecords.first?.isFavorite, true)

        store.favoritesOnly = false
        store.selectedTag = "ocr"
        XCTAssertEqual(store.filteredRecords.count, 1)
        XCTAssertEqual(store.filteredRecords.first?.mode, .ocr)

        store.selectedTag = nil
        store.searchText = "safari"
        XCTAssertEqual(store.filteredRecords.count, 1)
        XCTAssertEqual(store.filteredRecords.first?.sourceApp, "Safari")

        store.searchText = ""
        store.dateFilter = .last24Hours
        XCTAssertEqual(store.filteredRecords.count, 1)
        XCTAssertEqual(store.filteredRecords.first?.sourceApp, "Safari")

        store.dateFilter = .last7Days
        XCTAssertEqual(store.filteredRecords.count, 2)

        try? FileManager.default.removeItem(at: tempURL.deletingLastPathComponent())
    }

    func testTagNormalizationFavoriteToggleAndLoadRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("snippy-library-tests-\(UUID().uuidString)")
        let libraryURL = tempDir.appendingPathComponent("library.json")
        let store = CaptureLibraryStore(libraryURL: libraryURL)

        let record = CaptureRecord(
            id: UUID(),
            filePath: "/tmp/item.png",
            projectPath: nil,
            tags: [],
            sourceApp: "Preview",
            createdAt: Date(),
            modeRawValue: CaptureMode.region.rawValue,
            isFavorite: false
        )
        store.replaceAllRecords([record], persistToDisk: false)

        store.addTag("  #Release ", to: record.id)
        store.addTag("release", to: record.id)
        store.addTag("Docs", to: record.id)
        store.toggleFavorite(id: record.id)

        XCTAssertEqual(store.records.first?.tags, ["docs", "release"])
        XCTAssertEqual(store.records.first?.isFavorite, true)

        let reloaded = CaptureLibraryStore(libraryURL: libraryURL)
        XCTAssertEqual(reloaded.records.count, 1)
        XCTAssertEqual(reloaded.records.first?.tags, ["docs", "release"])
        XCTAssertEqual(reloaded.records.first?.isFavorite, true)

        try? FileManager.default.removeItem(at: tempDir)
    }
}
