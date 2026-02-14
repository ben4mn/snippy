import AppKit
import CoreGraphics
import Foundation
import XCTest
@testable import Snippy

@MainActor
final class EditorStoreTests: XCTestCase {
    func testAddLayerUndoRedoRoundTrip() {
        let store = EditorStore(image: makeImage(width: 120, height: 80), sourceMode: .region)
        store.activeTool = .shape

        store.addLayer(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 60, y: 40))
        XCTAssertEqual(store.document.layers.count, 1)
        XCTAssertTrue(store.canUndo)

        store.undo()
        XCTAssertEqual(store.document.layers.count, 0)
        XCTAssertTrue(store.canRedo)

        store.redo()
        XCTAssertEqual(store.document.layers.count, 1)
    }

    func testCropUpdatesCanvasAndDropsOutsideLayers() {
        let store = EditorStore(image: makeImage(width: 100, height: 100), sourceMode: .region)
        store.activeTool = .shape
        store.addLayer(from: CGPoint(x: 70, y: 70), to: CGPoint(x: 95, y: 95))

        store.applyCrop(CGRect(x: 0, y: 0, width: 40, height: 40))

        XCTAssertEqual(Int(store.document.canvasSize.width), 40)
        XCTAssertEqual(Int(store.document.canvasSize.height), 40)
        XCTAssertEqual(store.document.layers.count, 0)
    }

    func testStepToolAutoIncrementsStepNumbers() {
        let store = EditorStore(image: makeImage(width: 100, height: 100), sourceMode: .region)
        store.activeTool = .step

        store.addLayer(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 12, y: 12))
        store.addLayer(from: CGPoint(x: 30, y: 30), to: CGPoint(x: 35, y: 35))

        let stepLayers = store.document.layers.compactMap { layer -> StepLayer? in
            if case let .step(step) = layer {
                return step
            }
            return nil
        }
        XCTAssertEqual(stepLayers.count, 2)
        XCTAssertEqual(stepLayers[0].stepNumber, 1)
        XCTAssertEqual(stepLayers[1].stepNumber, 2)
    }

    func testSaveAndLoadProjectRoundTrip() throws {
        let store = EditorStore(image: makeImage(width: 96, height: 64), sourceMode: .window)
        store.activeTool = .text
        store.addLayer(from: CGPoint(x: 8, y: 8), to: CGPoint(x: 30, y: 20))

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("snippy-editor-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let projectURL = tempDir.appendingPathComponent("roundtrip.snippy")

        try store.saveProject(to: projectURL)
        let loaded = try EditorStore.makeStore(fromProjectURL: projectURL)

        XCTAssertEqual(loaded.document.layers.count, 1)
        XCTAssertEqual(Int(loaded.document.canvasSize.width), 96)
        XCTAssertEqual(Int(loaded.document.canvasSize.height), 64)

        try? FileManager.default.removeItem(at: tempDir)
    }

    private func makeImage(width: Int, height: Int) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )!
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }
}
