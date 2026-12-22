import Foundation
import Observation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case dark
    case light

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return L10n.tr("跟随系统")
        case .dark: return L10n.tr("黑橡暗夜")
        case .light: return L10n.tr("缟白手账")
        }
    }

    var systemImage: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .dark: return "moon.stars.fill"
        case .light: return "sun.max.fill"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

@Observable
@MainActor
final class FolioAppearanceManager {
    static let shared = FolioAppearanceManager()
    static let storageKey = "folio.appAppearance.v1"

    var selectedAppearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(selectedAppearance.rawValue, forKey: Self.storageKey)
        }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.storageKey) ?? AppAppearance.system.rawValue
        self.selectedAppearance = AppAppearance(rawValue: saved) ?? .system
    }

    var effectiveColorScheme: ColorScheme? {
        selectedAppearance.preferredColorScheme
    }
}

/// Unified neutral semantic palette for Foliot's dual appearances:
/// - Dark: Ebony Dark (黑橡暗夜 · #202F39 family)
/// - Light: Warm Silk Stationery (缟白手账 · #FCFBF7 / #F2ECDE + #202F39 ink)
struct FolioThemePalette {
    let isLight: Bool

    let canvasTop: Color
    let canvasBottom: Color
    let sheetBackground: Color

    let primaryText: Color
    let secondaryText: Color
    let tertiaryText: Color

    let surface: Color
    let surfaceStrong: Color
    let border: Color
    let dashedBorder: Color

    let primaryButtonBg: Color
    let primaryButtonFg: Color
    let selectedPillBg: Color
    let selectedPillFg: Color

    // Unified monochrome folder pocket tokens
    let pocketShellTop: Color
    let pocketShellBottom: Color
    let pocketLipTop: Color
    let pocketLipBottom: Color
    let pocketBorder: Color
    let pocketLipHairline: Color
    let pocketShadow: Color

    let overlayScrim: Color
    let chromePillFill: Color
    let chromePillBorder: Color

    // Restrained semantic accents (high contrast on both dark & warm paper)
    let accentBlue: Color
    let accentMint: Color
    let accentGold: Color
    let accentCrimson: Color
    let accentDestructive: Color

    static func resolve(for colorScheme: ColorScheme) -> FolioThemePalette {
        colorScheme == .light ? .silkLight : .ebonyDark
    }

    static let ebonyDark = FolioThemePalette(
        isLight: false,
        canvasTop: Color(red: 0.063, green: 0.082, blue: 0.110),
        canvasBottom: Color(red: 0.035, green: 0.047, blue: 0.067),
        sheetBackground: Color(red: 0.055, green: 0.071, blue: 0.094),
        primaryText: Color(red: 0.957, green: 0.969, blue: 0.976),
        secondaryText: Color(red: 0.863, green: 0.910, blue: 0.933).opacity(0.62),
        tertiaryText: Color(red: 0.863, green: 0.910, blue: 0.933).opacity(0.42),
        surface: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.06),
        surfaceStrong: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.11),
        border: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.13),
        dashedBorder: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.18),
        primaryButtonBg: Color(red: 0.957, green: 0.969, blue: 0.976),
        primaryButtonFg: Color(red: 0.063, green: 0.082, blue: 0.110),
        selectedPillBg: Color(red: 0.957, green: 0.969, blue: 0.976),
        selectedPillFg: Color(red: 0.063, green: 0.082, blue: 0.110),
        pocketShellTop: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.065),
        pocketShellBottom: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.025),
        pocketLipTop: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.96),
        pocketLipBottom: Color(red: 0.086, green: 0.129, blue: 0.161).opacity(0.98),
        pocketBorder: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.15),
        pocketLipHairline: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.20),
        pocketShadow: Color.black.opacity(0.32),
        overlayScrim: Color.black.opacity(0.46),
        chromePillFill: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.72),
        chromePillBorder: Color(red: 0.855, green: 0.914, blue: 0.824).opacity(0.22),
        accentBlue: Color(red: 0.48, green: 0.78, blue: 1.0),
        accentMint: Color(red: 0.48, green: 0.88, blue: 0.72),
        accentGold: Color(red: 0.96, green: 0.78, blue: 0.45),
        accentCrimson: Color(red: 0.94, green: 0.48, blue: 0.48),
        accentDestructive: Color(red: 1.0, green: 0.42, blue: 0.40)
    )

    static let silkLight = FolioThemePalette(
        isLight: true,
        canvasTop: Color(red: 0.988, green: 0.984, blue: 0.969),
        canvasBottom: Color(red: 0.965, green: 0.945, blue: 0.910),
        sheetBackground: Color(red: 0.976, green: 0.965, blue: 0.941),
        primaryText: Color(red: 0.125, green: 0.184, blue: 0.224),
        secondaryText: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.60),
        tertiaryText: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.42),
        surface: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.05),
        surfaceStrong: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.095),
        border: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.10),
        dashedBorder: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.20),
        primaryButtonBg: Color(red: 0.125, green: 0.184, blue: 0.224),
        primaryButtonFg: Color(red: 0.988, green: 0.984, blue: 0.969),
        selectedPillBg: Color(red: 0.125, green: 0.184, blue: 0.224),
        selectedPillFg: Color(red: 0.988, green: 0.984, blue: 0.969),
        pocketShellTop: Color(red: 0.937, green: 0.914, blue: 0.863),
        pocketShellBottom: Color(red: 0.914, green: 0.882, blue: 0.824),
        pocketLipTop: Color(red: 0.980, green: 0.969, blue: 0.937),
        pocketLipBottom: Color(red: 0.949, green: 0.925, blue: 0.871),
        pocketBorder: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.11),
        pocketLipHairline: Color.white.opacity(0.88),
        pocketShadow: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.09),
        overlayScrim: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.20),
        chromePillFill: Color(red: 0.988, green: 0.984, blue: 0.969).opacity(0.88),
        chromePillBorder: Color(red: 0.125, green: 0.184, blue: 0.224).opacity(0.14),
        accentBlue: Color(red: 0.004, green: 0.337, blue: 0.592),
        accentMint: Color(red: 0.173, green: 0.490, blue: 0.396),
        accentGold: Color(red: 0.690, green: 0.357, blue: 0.141),
        accentCrimson: Color(red: 0.720, green: 0.220, blue: 0.240),
        accentDestructive: Color(red: 0.82, green: 0.23, blue: 0.22)
    )
}
