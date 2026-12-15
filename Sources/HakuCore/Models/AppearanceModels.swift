import AppKit
import Foundation
import SwiftUI

public enum AppAppearanceMode: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.stars.fill"
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .system: L10n.t("跟随系统", "System", lang)
        case .light: L10n.t("浅色模式", "Light", lang)
        case .dark: L10n.t("深色模式", "Dark", lang)
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    public var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

public enum ButtonHoverStyle: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case appleTVParallax = "apple_tv"
    case glassHighlight = "glass_highlight"
    case none = "none"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .appleTVParallax: "cube.transparent"
        case .glassHighlight: "sparkle"
        case .none: "hand.raised.slash"
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .appleTVParallax: L10n.t("Apple TV 3D 视差", "Apple TV 3D Parallax", lang)
        case .glassHighlight: L10n.t("液态玻璃高亮", "Liquid Glass Highlight", lang)
        case .none: L10n.t("无动效", "None", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .appleTVParallax:
            L10n.t("随指针实时产生 3D 倾斜、分层位移与追光高光，移开立即丝滑回正。", "Interactive 3D tilt, depth parallax, and specular sheen with instant reset.", lang)
        case .glassHighlight:
            L10n.t("克制液态玻璃悬停：无 3D 形变，悬停时点亮柔和高光边框与微底色。", "Calm hover: smooth border & subtle specular glow without 3D tilt.", lang)
        case .none:
            L10n.t("关闭按钮悬停光斑与 3D 形变动效，最低功耗。", "Disables hover animations and specular effects for minimal energy usage.", lang)
        }
    }
}
