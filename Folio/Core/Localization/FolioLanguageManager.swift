import Foundation
import Observation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case en

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return L10n.tr("跟随系统")
        case .zhHans: return "简体中文"
        case .en: return "English"
        }
    }
}

@Observable
@MainActor
final class FolioLanguageManager {
    static let shared = FolioLanguageManager()
    static let storageKey = "folio.appLanguage.v1"

    var selectedLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: Self.storageKey)
        }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.storageKey) ?? AppLanguage.system.rawValue
        self.selectedLanguage = AppLanguage(rawValue: saved) ?? .system
    }

    var effectiveLocale: Locale {
        switch selectedLanguage {
        case .system:
            return .autoupdatingCurrent
        case .zhHans:
            return Locale(identifier: "zh-Hans")
        case .en:
            return Locale(identifier: "en")
        }
    }
}

enum L10n {
    /// Returns the bundle matching the user's in-app language preference (or system default).
    static var activeBundle: Bundle {
        let raw = UserDefaults.standard.string(forKey: FolioLanguageManager.storageKey) ?? AppLanguage.system.rawValue
        let lang = AppLanguage(rawValue: raw) ?? .system

        switch lang {
        case .system:
            return .main
        case .zhHans:
            if let path = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj"),
               let bundle = Bundle(path: path) {
                return bundle
            }
            return .main
        case .en:
            if let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
               let bundle = Bundle(path: path) {
                return bundle
            }
            return .main
        }
    }

    static var isEnglish: Bool {
        let raw = UserDefaults.standard.string(forKey: FolioLanguageManager.storageKey) ?? AppLanguage.system.rawValue
        if raw == AppLanguage.en.rawValue { return true }
        if raw == AppLanguage.zhHans.rawValue { return false }
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "zh"
        return !preferred.hasPrefix("zh")
    }

    static func tr(_ key: String) -> String {
        let raw = UserDefaults.standard.string(forKey: FolioLanguageManager.storageKey) ?? AppLanguage.system.rawValue
        if raw == AppLanguage.zhHans.rawValue {
            return key
        }
        return activeBundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func fmt(_ key: String, _ args: CVarArg...) -> String {
        let format = tr(key)
        return String(format: format, locale: isEnglish ? Locale(identifier: "en_US") : Locale(identifier: "zh_CN"), arguments: args)
    }
}
