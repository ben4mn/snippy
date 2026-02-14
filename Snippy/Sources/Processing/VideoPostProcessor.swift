import AVFoundation
import CoreGraphics
import Foundation
import QuartzCore

enum VideoPostProcessor {
    static func exportGIF(
        from videoURL: URL,
        outputURL: URL,
        fps: Double = 8,
        maxFrames: Int = 180
    ) async throws {
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration)
        let totalSeconds = duration.seconds
        guard totalSeconds > 0 else {
            throw CaptureError.videoRecordingFailed("Invalid video duration")
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true

        var frames: [CGImage] = []
        let step = 1.0 / max(fps, 1)
        var t = 0.0
        while t < totalSeconds && frames.count < maxFrames {
            let time = CMTime(seconds: t, preferredTimescale: 600)
            if let frame = try? generator.copyCGImage(at: time, actualTime: nil) {
                frames.append(frame)
            }
            t += step
        }

        guard !frames.isEmpty else {
            throw CaptureError.videoRecordingFailed("Failed to generate GIF frames")
        }

        if !ImageProcessor.createGIF(from: frames, frameDelay: step, outputURL: outputURL) {
            throw CaptureError.videoRecordingFailed("Failed to export GIF")
        }
    }

    static func trimVideo(
        inputURL: URL,
        outputURL: URL,
        startSeconds: Double,
        endSeconds: Double
    ) async throws {
        let asset = AVURLAsset(url: inputURL)
        let duration = try await asset.load(.duration).seconds
        let start = max(0, min(startSeconds, duration))
        let end = max(start, min(endSeconds, duration))
        let timeRange = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 600),
            end: CMTime(seconds: end, preferredTimescale: 600)
        )

        guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            throw CaptureError.videoRecordingFailed("Failed to create trim exporter")
        }
        try? FileManager.default.removeItem(at: outputURL)
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.timeRange = timeRange
        await exporter.export()

        if exporter.status != .completed {
            throw exporter.error ?? CaptureError.videoRecordingFailed("Trim export failed")
        }
    }

    static func burnInClickRipples(
        from videoURL: URL,
        outputURL: URL,
        events: [RecordingClickEvent],
        effectDuration: TimeInterval
    ) async throws {
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration)
        let totalDuration = duration.seconds
        guard totalDuration > 0 else {
            throw CaptureError.videoRecordingFailed("Invalid video duration")
        }
        let sanitizedEvents = sanitizeClickRippleEvents(events, totalDuration: totalDuration)
        guard !sanitizedEvents.isEmpty else {
            throw CaptureError.videoRecordingFailed("No valid click events to render")
        }

        let composition = AVMutableComposition()
        guard
            let sourceVideoTrack = try await asset.loadTracks(withMediaType: .video).first,
            let compositionVideoTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
        else {
            throw CaptureError.videoRecordingFailed("No video track found")
        }

        let timeRange = CMTimeRange(start: .zero, duration: duration)
        try compositionVideoTrack.insertTimeRange(timeRange, of: sourceVideoTrack, at: .zero)
        compositionVideoTrack.preferredTransform = sourceVideoTrack.preferredTransform

        if let sourceAudioTrack = try await asset.loadTracks(withMediaType: .audio).first,
           let compositionAudioTrack = composition.addMutableTrack(
               withMediaType: .audio,
               preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compositionAudioTrack.insertTimeRange(timeRange, of: sourceAudioTrack, at: .zero)
        }

        let renderSize = renderSizeForTrack(sourceVideoTrack)
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 60)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = timeRange
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compositionVideoTrack)
        layerInstruction.setTransform(sourceVideoTrack.preferredTransform, at: .zero)
        instruction.layerInstructions = [layerInstruction]
        videoComposition.instructions = [instruction]

        let parentLayer = CALayer()
        parentLayer.frame = CGRect(origin: .zero, size: renderSize)

        let videoLayer = CALayer()
        videoLayer.frame = CGRect(origin: .zero, size: renderSize)
        parentLayer.addSublayer(videoLayer)

        for event in sanitizedEvents {
            parentLayer.addSublayer(
                rippleLayer(
                    event: event,
                    renderSize: renderSize,
                    effectDuration: effectDuration
                )
            )
        }

        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: videoLayer,
            in: parentLayer
        )

        try? FileManager.default.removeItem(at: outputURL)
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw CaptureError.videoRecordingFailed("Failed to create click effect exporter")
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.videoComposition = videoComposition
        exporter.shouldOptimizeForNetworkUse = true
        await exporter.export()

        if exporter.status != .completed {
            throw exporter.error ?? CaptureError.videoRecordingFailed("Click effect export failed")
        }
    }

    static func sanitizeClickRippleEvents(
        _ events: [RecordingClickEvent],
        totalDuration: TimeInterval
    ) -> [RecordingClickEvent] {
        guard totalDuration > 0 else { return [] }
        return events
            .map { event in
                RecordingClickEvent(
                    timestamp: max(0, min(event.timestamp, totalDuration)),
                    normalizedX: max(0, min(event.normalizedX, 1)),
                    normalizedY: max(0, min(event.normalizedY, 1))
                )
            }
            .filter { $0.timestamp < totalDuration }
            .sorted { $0.timestamp < $1.timestamp }
    }

    static func burnInDrawStrokes(
        from videoURL: URL,
        outputURL: URL,
        strokes: [RecordingDrawStroke],
        lineWidth: CGFloat
    ) async throws {
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration)
        let totalDuration = duration.seconds
        guard totalDuration > 0 else {
            throw CaptureError.videoRecordingFailed("Invalid video duration")
        }
        let sanitizedStrokes = sanitizeDrawStrokes(strokes, totalDuration: totalDuration)
        guard !sanitizedStrokes.isEmpty else {
            throw CaptureError.videoRecordingFailed("No valid draw strokes to render")
        }

        let composition = AVMutableComposition()
        guard
            let sourceVideoTrack = try await asset.loadTracks(withMediaType: .video).first,
            let compositionVideoTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
        else {
            throw CaptureError.videoRecordingFailed("No video track found")
        }

        let timeRange = CMTimeRange(start: .zero, duration: duration)
        try compositionVideoTrack.insertTimeRange(timeRange, of: sourceVideoTrack, at: .zero)
        compositionVideoTrack.preferredTransform = sourceVideoTrack.preferredTransform

        if let sourceAudioTrack = try await asset.loadTracks(withMediaType: .audio).first,
           let compositionAudioTrack = composition.addMutableTrack(
               withMediaType: .audio,
               preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compositionAudioTrack.insertTimeRange(timeRange, of: sourceAudioTrack, at: .zero)
        }

        let renderSize = renderSizeForTrack(sourceVideoTrack)
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 60)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = timeRange
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compositionVideoTrack)
        layerInstruction.setTransform(sourceVideoTrack.preferredTransform, at: .zero)
        instruction.layerInstructions = [layerInstruction]
        videoComposition.instructions = [instruction]

        let parentLayer = CALayer()
        parentLayer.frame = CGRect(origin: .zero, size: renderSize)

        let videoLayer = CALayer()
        videoLayer.frame = CGRect(origin: .zero, size: renderSize)
        parentLayer.addSublayer(videoLayer)

        for stroke in sanitizedStrokes {
            parentLayer.addSublayer(
                drawStrokeLayer(
                    stroke: stroke,
                    renderSize: renderSize,
                    lineWidth: lineWidth
                )
            )
        }

        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: videoLayer,
            in: parentLayer
        )

        try? FileManager.default.removeItem(at: outputURL)
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw CaptureError.videoRecordingFailed("Failed to create draw annotation exporter")
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.videoComposition = videoComposition
        exporter.shouldOptimizeForNetworkUse = true
        await exporter.export()

        if exporter.status != .completed {
            throw exporter.error ?? CaptureError.videoRecordingFailed("Draw annotation export failed")
        }
    }

    static func sanitizeDrawStrokes(
        _ strokes: [RecordingDrawStroke],
        totalDuration: TimeInterval
    ) -> [RecordingDrawStroke] {
        guard totalDuration > 0 else { return [] }
        return strokes.compactMap { stroke in
            let points = stroke.points
                .map { point in
                    RecordingDrawPoint(
                        timestamp: max(0, min(point.timestamp, totalDuration)),
                        normalizedX: max(0, min(point.normalizedX, 1)),
                        normalizedY: max(0, min(point.normalizedY, 1))
                    )
                }
                .filter { $0.timestamp < totalDuration }
                .sorted { $0.timestamp < $1.timestamp }
            guard points.count > 1 else { return nil }
            return RecordingDrawStroke(points: points)
        }
    }

    static func burnInWebcamOverlay(
        from videoURL: URL,
        webcamURL: URL,
        outputURL: URL,
        position: RecordingOverlayPosition,
        sizePreset: RecordingOverlaySizePreset
    ) async throws {
        let baseAsset = AVURLAsset(url: videoURL)
        let webcamAsset = AVURLAsset(url: webcamURL)

        let baseDuration = try await baseAsset.load(.duration)
        let baseDurationSeconds = baseDuration.seconds
        guard baseDurationSeconds > 0 else {
            throw CaptureError.videoRecordingFailed("Invalid base video duration")
        }

        guard let baseSourceTrack = try await baseAsset.loadTracks(withMediaType: .video).first else {
            throw CaptureError.videoRecordingFailed("Base video track missing")
        }
        guard let webcamSourceTrack = try await webcamAsset.loadTracks(withMediaType: .video).first else {
            throw CaptureError.videoRecordingFailed("Webcam video track missing")
        }

        let composition = AVMutableComposition()
        guard
            let baseTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            ),
            let webcamTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
        else {
            throw CaptureError.videoRecordingFailed("Failed to create composition tracks")
        }

        let baseTimeRange = CMTimeRange(start: .zero, duration: baseDuration)
        try baseTrack.insertTimeRange(baseTimeRange, of: baseSourceTrack, at: .zero)

        let webcamDuration = try await webcamAsset.load(.duration)
        let overlayDuration = min(baseDuration.seconds, webcamDuration.seconds)
        guard overlayDuration > 0 else {
            throw CaptureError.videoRecordingFailed("Invalid webcam duration")
        }
        let webcamTimeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: overlayDuration, preferredTimescale: 600))
        try webcamTrack.insertTimeRange(webcamTimeRange, of: webcamSourceTrack, at: .zero)

        if let baseAudioTrack = try await baseAsset.loadTracks(withMediaType: .audio).first,
           let compositionAudioTrack = composition.addMutableTrack(
               withMediaType: .audio,
               preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compositionAudioTrack.insertTimeRange(baseTimeRange, of: baseAudioTrack, at: .zero)
        }

        let renderSize = renderSizeForTrack(baseSourceTrack)
        let baseTransform = baseSourceTrack.preferredTransform

        let webcamRect = CGRect(origin: .zero, size: webcamSourceTrack.naturalSize).applying(webcamSourceTrack.preferredTransform)
        let webcamNormalizedTransform = webcamSourceTrack.preferredTransform.concatenating(
            CGAffineTransform(translationX: -webcamRect.minX, y: -webcamRect.minY)
        )
        let webcamAspectRatio = max(abs(webcamRect.width), 1) / max(abs(webcamRect.height), 1)
        let pipFrame = pictureInPictureFrame(
            renderSize: renderSize,
            contentAspectRatio: webcamAspectRatio,
            position: position,
            sizePreset: sizePreset
        )
        let webcamScale = CGAffineTransform(
            scaleX: pipFrame.width / max(abs(webcamRect.width), 1),
            y: pipFrame.height / max(abs(webcamRect.height), 1)
        )
        let webcamTranslate = CGAffineTransform(translationX: pipFrame.minX, y: pipFrame.minY)
        let webcamTransform = webcamNormalizedTransform.concatenating(webcamScale).concatenating(webcamTranslate)

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 60)

        let baseInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: baseTrack)
        baseInstruction.setTransform(baseTransform, at: .zero)
        let webcamInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: webcamTrack)
        webcamInstruction.setTransform(webcamTransform, at: .zero)

        let mainInstruction = AVMutableVideoCompositionInstruction()
        mainInstruction.timeRange = webcamTimeRange
        mainInstruction.layerInstructions = [webcamInstruction, baseInstruction]

        if overlayDuration < baseDuration.seconds {
            let tailInstruction = AVMutableVideoCompositionInstruction()
            tailInstruction.timeRange = CMTimeRange(
                start: CMTime(seconds: overlayDuration, preferredTimescale: 600),
                duration: CMTime(seconds: baseDuration.seconds - overlayDuration, preferredTimescale: 600)
            )
            tailInstruction.layerInstructions = [baseInstruction]
            videoComposition.instructions = [mainInstruction, tailInstruction]
        } else {
            videoComposition.instructions = [mainInstruction]
        }

        try? FileManager.default.removeItem(at: outputURL)
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw CaptureError.videoRecordingFailed("Failed to create webcam overlay exporter")
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.videoComposition = videoComposition
        exporter.shouldOptimizeForNetworkUse = true
        await exporter.export()

        if exporter.status != .completed {
            throw exporter.error ?? CaptureError.videoRecordingFailed("Webcam overlay export failed")
        }
    }

    static func pictureInPictureFrame(
        renderSize: CGSize,
        contentAspectRatio: CGFloat,
        position: RecordingOverlayPosition,
        sizePreset: RecordingOverlaySizePreset
    ) -> CGRect {
        let margin: CGFloat = 14
        let safeAspect = max(contentAspectRatio, 0.2)
        let width = max(120, renderSize.width * sizePreset.widthRatio)
        let height = width / safeAspect

        let x: CGFloat
        switch position {
        case .topLeft, .bottomLeft:
            x = margin
        case .topRight, .bottomRight:
            x = max(margin, renderSize.width - width - margin)
        }

        let y: CGFloat
        switch position {
        case .topLeft, .topRight:
            y = max(margin, renderSize.height - height - margin)
        case .bottomLeft, .bottomRight:
            y = margin
        }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private static func renderSizeForTrack(_ track: AVAssetTrack) -> CGSize {
        let transformed = CGRect(origin: .zero, size: track.naturalSize).applying(track.preferredTransform)
        return CGSize(width: abs(transformed.width), height: abs(transformed.height))
    }

    private static func rippleLayer(
        event: RecordingClickEvent,
        renderSize: CGSize,
        effectDuration: TimeInterval
    ) -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 140, height: 140)
        layer.position = CGPoint(
            x: renderSize.width * event.normalizedX,
            y: renderSize.height * event.normalizedY
        )
        layer.opacity = 0

        let ring = CAShapeLayer()
        ring.path = CGPath(ellipseIn: CGRect(x: 40, y: 40, width: 60, height: 60), transform: nil)
        ring.fillColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.08)
        ring.strokeColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.95)
        ring.lineWidth = 3
        layer.addSublayer(ring)

        let dot = CAShapeLayer()
        dot.path = CGPath(ellipseIn: CGRect(x: 64, y: 64, width: 12, height: 12), transform: nil)
        dot.fillColor = CGColor(red: 1, green: 0.25, blue: 0.25, alpha: 0.95)
        layer.addSublayer(dot)

        let begin = AVCoreAnimationBeginTimeAtZero + event.timestamp

        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.2
        scale.toValue = 1.55
        scale.duration = effectDuration
        scale.beginTime = begin
        scale.timingFunction = CAMediaTimingFunction(name: .easeOut)

        let opacity = CAKeyframeAnimation(keyPath: "opacity")
        opacity.values = [0.95, 0.9, 0.0]
        opacity.keyTimes = [0, 0.45, 1]
        opacity.duration = effectDuration
        opacity.beginTime = begin
        opacity.timingFunction = CAMediaTimingFunction(name: .easeOut)

        let group = CAAnimationGroup()
        group.animations = [scale, opacity]
        group.duration = effectDuration
        group.beginTime = begin
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false

        layer.add(group, forKey: "snippy-click-ripple")
        return layer
    }

    private static func drawStrokeLayer(
        stroke: RecordingDrawStroke,
        renderSize: CGSize,
        lineWidth: CGFloat
    ) -> CALayer {
        let path = CGMutablePath()
        let start = CGPoint(
            x: renderSize.width * stroke.points[0].normalizedX,
            y: renderSize.height * stroke.points[0].normalizedY
        )
        path.move(to: start)
        for point in stroke.points.dropFirst() {
            path.addLine(to: CGPoint(
                x: renderSize.width * point.normalizedX,
                y: renderSize.height * point.normalizedY
            ))
        }

        let shape = CAShapeLayer()
        shape.path = path
        shape.fillColor = CGColor.clear
        shape.strokeColor = CGColor(red: 1, green: 0.95, blue: 0.2, alpha: 0.95)
        shape.lineWidth = lineWidth
        shape.lineCap = .round
        shape.lineJoin = .round
        shape.strokeEnd = 0

        let startTimestamp = stroke.points.first?.timestamp ?? 0
        let endTimestamp = stroke.points.last?.timestamp ?? startTimestamp
        let duration = max(0.08, endTimestamp - startTimestamp)
        let begin = AVCoreAnimationBeginTimeAtZero + startTimestamp

        let drawAnimation = CABasicAnimation(keyPath: "strokeEnd")
        drawAnimation.fromValue = 0
        drawAnimation.toValue = 1
        drawAnimation.duration = duration
        drawAnimation.beginTime = begin
        drawAnimation.timingFunction = CAMediaTimingFunction(name: .linear)

        let opacityAnimation = CABasicAnimation(keyPath: "opacity")
        opacityAnimation.fromValue = 0
        opacityAnimation.toValue = 1
        opacityAnimation.duration = 0.001
        opacityAnimation.beginTime = begin

        let group = CAAnimationGroup()
        group.animations = [drawAnimation, opacityAnimation]
        group.duration = duration
        group.beginTime = begin
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false

        shape.add(group, forKey: "snippy-draw-stroke")
        return shape
    }
}
