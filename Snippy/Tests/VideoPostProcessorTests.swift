import XCTest
@testable import Snippy

final class VideoPostProcessorTests: XCTestCase {
    func testSanitizeClickRippleEventsClampsSortsAndFilters() {
        let events = [
            RecordingClickEvent(timestamp: 5, normalizedX: 1.4, normalizedY: -0.2),
            RecordingClickEvent(timestamp: -1, normalizedX: -0.5, normalizedY: 0.5),
            RecordingClickEvent(timestamp: 1.2, normalizedX: 0.4, normalizedY: 0.6),
            RecordingClickEvent(timestamp: 9.9, normalizedX: 0.5, normalizedY: 0.5)
        ]

        let result = VideoPostProcessor.sanitizeClickRippleEvents(events, totalDuration: 6)

        XCTAssertEqual(result.count, 3)
        XCTAssertEqual(result[0].timestamp, 0, accuracy: 0.001)
        XCTAssertEqual(result[0].normalizedX, 0, accuracy: 0.001)
        XCTAssertEqual(result[0].normalizedY, 0.5, accuracy: 0.001)

        XCTAssertEqual(result[1].timestamp, 1.2, accuracy: 0.001)
        XCTAssertEqual(result[1].normalizedX, 0.4, accuracy: 0.001)
        XCTAssertEqual(result[1].normalizedY, 0.6, accuracy: 0.001)

        XCTAssertEqual(result[2].timestamp, 5, accuracy: 0.001)
        XCTAssertEqual(result[2].normalizedX, 1, accuracy: 0.001)
        XCTAssertEqual(result[2].normalizedY, 0, accuracy: 0.001)
    }

    func testSanitizeClickRippleEventsReturnsEmptyForInvalidDuration() {
        let events = [RecordingClickEvent(timestamp: 1, normalizedX: 0.5, normalizedY: 0.5)]
        XCTAssertTrue(VideoPostProcessor.sanitizeClickRippleEvents(events, totalDuration: 0).isEmpty)
    }

    func testSanitizeDrawStrokesClampsAndDropsInvalidStrokes() {
        let strokes = [
            RecordingDrawStroke(
                points: [
                    RecordingDrawPoint(timestamp: -1, normalizedX: -0.2, normalizedY: 0.3),
                    RecordingDrawPoint(timestamp: 2, normalizedX: 1.4, normalizedY: 0.7),
                    RecordingDrawPoint(timestamp: 10, normalizedX: 0.6, normalizedY: 1.2)
                ]
            ),
            RecordingDrawStroke(
                points: [
                    RecordingDrawPoint(timestamp: 1, normalizedX: 0.2, normalizedY: 0.2)
                ]
            )
        ]

        let result = VideoPostProcessor.sanitizeDrawStrokes(strokes, totalDuration: 5)

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].points.count, 2)
        XCTAssertEqual(result[0].points[0].timestamp, 0, accuracy: 0.001)
        XCTAssertEqual(result[0].points[0].normalizedX, 0, accuracy: 0.001)
        XCTAssertEqual(result[0].points[0].normalizedY, 0.3, accuracy: 0.001)
        XCTAssertEqual(result[0].points[1].timestamp, 2, accuracy: 0.001)
        XCTAssertEqual(result[0].points[1].normalizedX, 1, accuracy: 0.001)
        XCTAssertEqual(result[0].points[1].normalizedY, 0.7, accuracy: 0.001)
    }

    func testSanitizeDrawStrokesReturnsEmptyForInvalidDuration() {
        let strokes = [
            RecordingDrawStroke(
                points: [
                    RecordingDrawPoint(timestamp: 1, normalizedX: 0.2, normalizedY: 0.2),
                    RecordingDrawPoint(timestamp: 2, normalizedX: 0.3, normalizedY: 0.3)
                ]
            )
        ]

        XCTAssertTrue(VideoPostProcessor.sanitizeDrawStrokes(strokes, totalDuration: 0).isEmpty)
    }

    func testPictureInPictureFramePlacesInConfiguredCorner() {
        let frame = VideoPostProcessor.pictureInPictureFrame(
            renderSize: CGSize(width: 1920, height: 1080),
            contentAspectRatio: 16.0 / 9.0,
            position: .topRight,
            sizePreset: .small
        )

        XCTAssertGreaterThan(frame.minX, 1920 * 0.7)
        XCTAssertGreaterThan(frame.minY, 1080 * 0.7)
        XCTAssertLessThan(frame.maxX, 1920 + 0.001)
        XCTAssertLessThan(frame.maxY, 1080 + 0.001)
    }

    func testPictureInPictureFrameRespectsBottomLeftMarginAndMinimumWidth() {
        let frame = VideoPostProcessor.pictureInPictureFrame(
            renderSize: CGSize(width: 320, height: 180),
            contentAspectRatio: 2.0,
            position: .bottomLeft,
            sizePreset: .small
        )

        XCTAssertEqual(frame.minX, 14, accuracy: 0.001)
        XCTAssertEqual(frame.minY, 14, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(frame.width, 120)
    }
}
