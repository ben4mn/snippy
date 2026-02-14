import Foundation
import XCTest
@testable import Snippy

@MainActor
final class TemplateStoreTests: XCTestCase {
    func testMoveAppendRemoveRenumbersSteps() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("snippy-template-tests-\(UUID().uuidString)")
        let store = TemplateStore(directoryURL: tempDir)

        var template = TemplateDocument(
            id: UUID(),
            title: "Template",
            createdAt: Date(),
            layout: .process,
            sections: [
                TemplateSection(
                    id: UUID(),
                    heading: "Process",
                    blocks: [
                        TemplateBlock(id: UUID(), stepNumber: 1, title: "A", note: nil, captureRecordID: nil),
                        TemplateBlock(id: UUID(), stepNumber: 2, title: "B", note: nil, captureRecordID: nil),
                        TemplateBlock(id: UUID(), stepNumber: 3, title: "C", note: nil, captureRecordID: nil)
                    ]
                )
            ],
            footer: nil
        )
        store.save(template)

        let sectionID = template.sections[0].id
        let middleBlockID = template.sections[0].blocks[1].id

        store.moveBlock(templateID: template.id, sectionID: sectionID, blockID: middleBlockID, direction: -1)
        XCTAssertEqual(store.templates.first?.sections[0].blocks.map(\.stepNumber), [1, 2, 3])

        store.appendBlock(templateID: template.id, sectionID: sectionID)
        XCTAssertEqual(store.templates.first?.sections[0].blocks.last?.stepNumber, 4)

        if let lastID = store.templates.first?.sections[0].blocks.last?.id {
            store.removeBlock(templateID: template.id, sectionID: sectionID, blockID: lastID)
        } else {
            XCTFail("Missing last block")
        }
        XCTAssertEqual(store.templates.first?.sections[0].blocks.map(\.stepNumber), [1, 2, 3])

        try? FileManager.default.removeItem(at: tempDir)
    }

    func testMarkdownExportUsesSafeFilenameAndIncludesCapturePath() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("snippy-template-tests-\(UUID().uuidString)")
        let templateStore = TemplateStore(directoryURL: tempDir)
        let libraryURL = tempDir.appendingPathComponent("library.json")
        let libraryStore = CaptureLibraryStore(libraryURL: libraryURL)

        let recordID = UUID()
        let record = CaptureRecord(
            id: recordID,
            filePath: "/tmp/path/example.png",
            projectPath: nil,
            tags: [],
            sourceApp: "Safari",
            createdAt: Date(),
            modeRawValue: CaptureMode.region.rawValue,
            isFavorite: false
        )
        libraryStore.replaceAllRecords([record], persistToDisk: false)

        let template = TemplateDocument(
            id: UUID(),
            title: "Team: Flow / v1?",
            createdAt: Date(),
            layout: .process,
            sections: [
                TemplateSection(
                    id: UUID(),
                    heading: "Process",
                    blocks: [
                        TemplateBlock(
                            id: UUID(),
                            stepNumber: 1,
                            title: "Capture",
                            note: "Open the page",
                            captureRecordID: recordID
                        )
                    ]
                )
            ],
            footer: "Footer"
        )
        templateStore.save(template)

        guard let exportedURL = templateStore.exportMarkdown(templateID: template.id, library: libraryStore) else {
            return XCTFail("Expected exported markdown URL")
        }
        XCTAssertFalse(exportedURL.lastPathComponent.contains(":"))
        XCTAssertFalse(exportedURL.lastPathComponent.contains("/"))
        XCTAssertFalse(exportedURL.lastPathComponent.contains("?"))

        let markdown = try String(contentsOf: exportedURL, encoding: .utf8)
        XCTAssertTrue(markdown.contains("Capture: /tmp/path/example.png"))

        try? FileManager.default.removeItem(at: tempDir)
    }
}
