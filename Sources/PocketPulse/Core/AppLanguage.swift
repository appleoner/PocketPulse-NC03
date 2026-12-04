import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case zhHans = "zh-Hans"
    case en = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return L10n.t("跟随系统", "System")
        case .zhHans: return "简体中文"
        case .en:     return "English"
        }
    }

    public var resolvedIsEnglish: Bool {
        switch self {
        case .en:
            return true
        case .zhHans:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "zh"
            return !preferred.hasPrefix("zh")
        }
    }
}

public enum L10n {
    nonisolated(unsafe) public static var current: AppLanguage = .system

    public static var isEnglish: Bool {
        current.resolvedIsEnglish
    }

    public static func t(_ zh: String, _ en: String) -> String {
        isEnglish ? en : zh
    }
}
