import CoreGraphics
import Foundation
import HakuCore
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
    case auto
    case japanese
    case english
    case korean
    case simplifiedChinese
    case traditionalChinese

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto (Multi-Language)"
        case .japanese: return "Japanese (日本語)"
        case .english: return "English"
        case .korean: return "Korean (한국어)"
        case .simplifiedChinese: return "Chinese (简体)"
        case .traditionalChinese: return "Chinese (繁體)"
        }
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动识别 (多语种)", "Auto (Multi-Language)", lang)
        case .japanese: return "Japanese (日本語)"
        case .english: return "English"
        case .korean: return "Korean (한국어)"
        case .simplifiedChinese: return "Chinese (简体)"
        case .traditionalChinese: return "Chinese (繁體)"
        }
    }

    public func shortLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动", "Auto", lang)
        case .japanese: return L10n.t("日", "JA", lang)
        case .english: return L10n.t("英", "EN", lang)
        case .korean: return L10n.t("韩", "KO", lang)
        case .simplifiedChinese: return L10n.t("简中", "简", lang)
        case .traditionalChinese: return L10n.t("繁中", "繁", lang)
        }
    }

    public var recognitionLanguages: [String] {
        switch self {
        case .auto: return ["ja-JP", "en-US", "zh-Hans", "zh-Hant", "ko-KR"]
        case .japanese: return ["ja-JP", "en-US"]
        case .english: return ["en-US"]
        case .korean: return ["ko-KR", "en-US"]
        case .simplifiedChinese: return ["zh-Hans", "en-US"]
        case .traditionalChinese: return ["zh-Hant", "en-US"]
        }
    }

    public var translationSourceLanguage: TranslationLanguageCode {
        switch self {
        case .auto: return .auto
        case .japanese: return .japanese
        case .english: return .english
        case .korean: return .korean
        case .simplifiedChinese: return .zhHans
        case .traditionalChinese: return .zhHant
        }
    }
}

public struct LocalOCREngine: Sendable {
    public init() {}

    public func recognizeText(
        in image: CGImage,
        preset: OCRLanguagePreset = .auto
    ) async throws -> OCRResult {
        let start = CFAbsoluteTimeGetCurrent()
        let isAuto = (preset == .auto)
        let languages = preset.recognitionLanguages

        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = isAuto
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
