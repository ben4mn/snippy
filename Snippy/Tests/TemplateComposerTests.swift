import XCTest
@testable import Snippy

@MainActor
final class TemplateComposerTests: XCTestCase {
    func testStepSessionUsesProcessLayoutByDefault() {
        let session = StepCaptureSession(title: "Flow")
        session.addEvent(title: "Open app")
        session.addEvent(title: "Click button")

        let document = TemplateComposer.fromStepSession(session)

        XCTAssertEqual(document.layout, .process)
        XCTAssertEqual(document.sections.count, 1)
        XCTAssertEqual(document.sections.first?.heading, "Process")
        XCTAssertEqual(document.sections.first?.blocks.count, 2)
        XCTAssertEqual(document.sections.first?.blocks.first?.stepNumber, 1)
        XCTAssertEqual(document.sections.first?.blocks.last?.stepNumber, 2)
    }

    func testComparisonLayoutSplitsSections() {
        let records = (1...4).map { index in
            CaptureRecord(
                id: UUID(),
                filePath: "/tmp/capture\(index).png",
                projectPath: nil,
                tags: [],
                sourceApp: "App\(index)",
                createdAt: Date().addingTimeInterval(Double(index)),
                modeRawValue: CaptureMode.region.rawValue,
                isFavorite: false
            )
        }

        let document = TemplateComposer.fromCaptureRecords(records, title: "Compare", layout: .comparison)

        XCTAssertEqual(document.layout, .comparison)
        XCTAssertEqual(document.sections.count, 2)
        XCTAssertEqual(document.sections[0].heading, "Before")
        XCTAssertEqual(document.sections[1].heading, "After")
        XCTAssertEqual(document.sections[0].blocks.map(\.stepNumber), [1, 2])
        XCTAssertEqual(document.sections[1].blocks.map(\.stepNumber), [1, 2])
    }
}
