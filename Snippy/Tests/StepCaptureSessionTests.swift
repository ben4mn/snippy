import Foundation
import XCTest
@testable import Snippy

@MainActor
final class StepCaptureSessionTests: XCTestCase {
    func testRemoveEventRenumbersStepTitlesOnly() {
        let session = StepCaptureSession(title: "Flow")
        session.addEvent(title: nil)
        session.addEvent(title: "Custom title")
        session.addEvent(title: "Step 3")

        let firstID = session.events[0].id
        session.removeEvent(id: firstID)

        XCTAssertEqual(session.events.count, 2)
        XCTAssertEqual(session.events[0].title, "Custom title")
        XCTAssertEqual(session.events[1].title, "Step 2")
    }
}
