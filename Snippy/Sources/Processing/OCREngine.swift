import Vision
import CoreGraphics

final class OCREngine {

    /// Recognize text in a CGImage and return the combined string
    func recognizeText(
        in image: CGImage,
        recognitionLevel: VNRequestTextRecognitionLevel = .accurate,
        languages: [String]? = nil
    ) throws -> String {
        var recognizedText = ""
        var recognitionError: Error?

        let request = VNRecognizeTextRequest { request, error in
            if let error {
                recognitionError = error
                return
            }

            guard let observations = request.results as? [VNRecognizedTextObservation] else { return }

            recognizedText = observations
                .compactMap { observation in
                    observation.topCandidates(1).first?.string
                }
                .joined(separator: "\n")
        }

        request.recognitionLevel = recognitionLevel
        request.usesLanguageCorrection = true

        if let languages {
            request.recognitionLanguages = languages
        }

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])

        if let error = recognitionError {
            throw CaptureError.ocrFailed(error.localizedDescription)
        }

        return recognizedText
    }

    /// Recognize text with bounding box information
    func recognizeTextWithBounds(
        in image: CGImage
    ) throws -> [(text: String, bounds: CGRect, confidence: Float)] {
        var results: [(text: String, bounds: CGRect, confidence: Float)] = []
        var recognitionError: Error?

        let request = VNRecognizeTextRequest { request, error in
            if let error {
                recognitionError = error
                return
            }

            guard let observations = request.results as? [VNRecognizedTextObservation] else { return }

            for observation in observations {
                guard let candidate = observation.topCandidates(1).first else { continue }
                results.append((
                    text: candidate.string,
                    bounds: observation.boundingBox,
                    confidence: candidate.confidence
                ))
            }
        }

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])

        if let error = recognitionError {
            throw CaptureError.ocrFailed(error.localizedDescription)
        }

        return results
    }
}
