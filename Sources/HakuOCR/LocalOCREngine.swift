import CoreGraphics
import Foundation
import Vision

public struct OCRLineObservation: Identifiable, Sendable, Hashable {
    public let id = UUID()
    public let text: String
    public let confidence: Float

    public init(text: String, confidence: Float) {
        self.text = text
        self.confidence = confidence
    }
}

public struct OCRResult: Sendable, Hashable {
    public let text: String
    public let lines: [OCRLineObservation]
    public let elapsedMilliseconds: Int

    public init(text: String, lines: [OCRLineObservation], elapsedMilliseconds: Int) {
        self.text = text
        self.lines = lines
        self.elapsedMilliseconds = elapsedMilliseconds
    }
}

public enum OCRLanguagePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case japanese
    case simplifiedChinese
    case traditionalChinese
    case english

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .japanese: return "Japanese (日本語)"
        case .simplifiedChinese: return "Chinese (简体)"
        case .traditionalChinese: return "Chinese (繁體)"
        case .english: return "English"
        }
    }

    public var recognitionLanguages: [String] {
        switch self {
        case .japanese: return ["ja-JP", "en-US"]
        case .simplifiedChinese: return ["zh-Hans", "en-US"]
        case .traditionalChinese: return ["zh-Hant", "en-US"]
        case .english: return ["en-US"]
        }
    }
}

public struct LocalOCREngine: Sendable {
    public init() {}

    public func recognizeText(
        in image: CGImage,
        preset: OCRLanguagePreset = .japanese
    ) async throws -> OCRResult {
        let start = CFAbsoluteTimeGetCurrent()
        let languages = preset.recognitionLanguages

        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = languages

            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            try handler.perform([request])

            let observations = request.results ?? []
            var lines: [OCRLineObservation] = []
            lines.reserveCapacity(observations.count)

            for obs in observations {
                if let candidate = obs.topCandidates(1).first {
                    let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        lines.append(OCRLineObservation(text: trimmed, confidence: candidate.confidence))
                    }
                }
            }

            let joined = lines.map(\.text).joined(separator: "\n")
            let elapsedMs = Int((CFAbsoluteTimeGetCurrent() - start) * 1000)
            return OCRResult(text: joined, lines: lines, elapsedMilliseconds: elapsedMs)
        }.value
    }
}
