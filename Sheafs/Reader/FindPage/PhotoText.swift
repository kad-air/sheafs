import CoreVideo
import ImageIO
import SheafsKit
import Vision

/// The text in a photo or a camera frame, line by line (Vision, on the device), in pixels with y
/// growing downwards, as `PageColumns` wants it.
nonisolated enum PhotoText {
    static func lines(in image: CGImage, orientation: CGImagePropertyOrientation = .up, language: String?) async throws -> [PhotoLine] {
        let found = try await request(language: language).perform(on: image, orientation: orientation)
        return lines(found, width: image.width, height: image.height, orientation: orientation)
    }

    static func lines(in frame: CameraFrame, orientation: CGImagePropertyOrientation, language: String?) async throws -> [PhotoLine] {
        let found = try await request(language: language).perform(on: frame.buffer, orientation: orientation)
        return lines(found, width: CVPixelBufferGetWidth(frame.buffer), height: CVPixelBufferGetHeight(frame.buffer), orientation: orientation)
    }

    private static func request(language: String?) -> RecognizeTextRequest {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        if let code = language.map({ Locale.Language(identifier: $0) })?.languageCode {
            let supported = request.supportedRecognitionLanguages.filter { $0.languageCode == code }
            if !supported.isEmpty { request.recognitionLanguages = supported }
        }
        return request
    }

    private static func lines(_ found: [RecognizedTextObservation], width: Int, height: Int,
                              orientation: CGImagePropertyOrientation) -> [PhotoLine] {
        let turned = [.left, .right, .leftMirrored, .rightMirrored].contains(orientation)
        let across = Double(turned ? height : width), down = Double(turned ? width : height)
        func point(_ a: NormalizedPoint, _ b: NormalizedPoint) -> PhotoLine.Point {
            PhotoLine.Point(x: Double(a.x + b.x) / 2 * across, y: (1 - Double(a.y + b.y) / 2) * down)
        }
        return found.compactMap { line in
            guard let text = line.topCandidates(1).first?.string else { return nil }
            let tall = hypot(Double(line.topLeft.x - line.bottomLeft.x) * across, Double(line.topLeft.y - line.bottomLeft.y) * down)
            return PhotoLine(text: text, start: point(line.topLeft, line.bottomLeft), end: point(line.topRight, line.bottomRight), height: tall)
        }
    }
}
