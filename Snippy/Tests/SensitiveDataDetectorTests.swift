import XCTest
@testable import Snippy

final class SensitiveDataDetectorTests: XCTestCase {
    func testContainsSensitivePatternDetectsEmailPhoneAndCardLikeText() {
        XCTAssertTrue(SensitiveDataDetector.containsSensitivePattern("contact: a.user@example.com"))
        XCTAssertTrue(SensitiveDataDetector.containsSensitivePattern("Call me at (555) 123-4567"))
        XCTAssertTrue(SensitiveDataDetector.containsSensitivePattern("Card 4111 1111 1111 1111"))
    }

    func testContainsSensitivePatternIgnoresPlainText() {
        XCTAssertFalse(SensitiveDataDetector.containsSensitivePattern("Open Snippy and capture a window"))
    }
}
