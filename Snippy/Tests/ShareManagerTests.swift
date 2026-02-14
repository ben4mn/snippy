import Foundation
import XCTest
@testable import Snippy

@MainActor
final class ShareManagerTests: XCTestCase {
    func testShareRetriesUntilSuccess() async {
        let destination = SequencedShareDestination(results: [
            .failed("Temporary outage"),
            .success("Delivered")
        ])
        let manager = ShareManager(destinations: [destination], retryDelayNanoseconds: 0)

        await manager.share(record: sampleRecord(), destinationID: destination.id, maxAttempts: 3)

        XCTAssertEqual(manager.lastAttemptCount, 2)
        XCTAssertEqual(destination.callCount, 2)
        guard let last = manager.lastResult else {
            return XCTFail("Expected share result")
        }
        XCTAssertEqual(last.message, "Delivered")
        if case .success = last.status {
            // Expected
        } else {
            XCTFail("Expected success status")
        }
    }

    func testShareAnnotatesFailureAfterRetries() async {
        let destination = SequencedShareDestination(results: [
            .failed("Webhook status 500")
        ])
        let manager = ShareManager(destinations: [destination], retryDelayNanoseconds: 0)

        await manager.share(record: sampleRecord(), destinationID: destination.id, maxAttempts: 3)

        XCTAssertEqual(manager.lastAttemptCount, 3)
        XCTAssertEqual(destination.callCount, 3)
        guard let last = manager.lastResult else {
            return XCTFail("Expected share result")
        }
        XCTAssertTrue(last.message.contains("after 3 attempts"))
        if case .failed = last.status {
            // Expected
        } else {
            XCTFail("Expected failed status")
        }
    }

    func testShareTreatsZeroMaxAttemptsAsSingleAttempt() async {
        let destination = SequencedShareDestination(results: [
            .failed("No path")
        ])
        let manager = ShareManager(destinations: [destination], retryDelayNanoseconds: 0)

        await manager.share(record: sampleRecord(), destinationID: destination.id, maxAttempts: 0)

        XCTAssertEqual(manager.lastAttemptCount, 1)
        XCTAssertEqual(destination.callCount, 1)
    }

    private func sampleRecord() -> CaptureRecord {
        CaptureRecord(
            id: UUID(),
            filePath: "/tmp/sample.png",
            projectPath: nil,
            tags: [],
            sourceApp: "Tests",
            createdAt: Date(),
            modeRawValue: CaptureMode.region.rawValue,
            isFavorite: false
        )
    }
}

private struct TestShareResult {
    let status: ShareStatus
    let message: String

    static func success(_ message: String) -> TestShareResult {
        TestShareResult(status: .success, message: message)
    }

    static func failed(_ message: String) -> TestShareResult {
        TestShareResult(status: .failed, message: message)
    }
}

@MainActor
private final class SequencedShareDestination: ShareDestination {
    let id = "test"
    let displayName = "Test"
    private let results: [TestShareResult]
    private(set) var callCount = 0

    init(results: [TestShareResult]) {
        self.results = results
    }

    func share(record: CaptureRecord) async -> ShareResult {
        let result = results[min(callCount, results.count - 1)]
        callCount += 1
        return ShareResult(
            destinationID: id,
            destinationName: displayName,
            status: result.status,
            message: result.message,
            url: nil,
            timestamp: Date()
        )
    }
}
