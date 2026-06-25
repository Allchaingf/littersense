//
//  Theme.swift
//  LitterSense
//
//  Design system: colors, typography, gradients.
//  Identity is a dark, warm "litter" palette. Every color is dynamic
//  (light/dark) so the app recolors instantly when the scheme is forced
//  via preferredColorScheme. A tasteful warm-cream light companion is
//  provided so light mode stays legible.
//

import SwiftUI

// MARK: - Hex helpers

extension UIColor {
    /// Create a UIColor from a "#RRGGBB" or "RRGGBB" (or 8-digit "RRGGBBAA") hex string.
    convenience init(hexString: String) {
        var hex = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }

        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)

        let r, g, b, a: CGFloat
        switch hex.count {
        case 8:
            r = CGFloat((value & 0xFF00_0000) >> 24) / 255
            g = CGFloat((value & 0x00FF_0000) >> 16) / 255
            b = CGFloat((value & 0x0000_FF00) >> 8) / 255
            a = CGFloat(value & 0x0000_00FF) / 255
        default: // treat as 6 digit
            r = CGFloat((value & 0xFF0000) >> 16) / 255
            g = CGFloat((value & 0x00FF00) >> 8) / 255
            b = CGFloat(value & 0x0000FF) / 255
            a = 1.0
        }
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    /// A color that resolves differently in light vs. dark interface styles.
    static func adaptive(light: String, dark: String) -> UIColor {
        let l = UIColor(hexString: light)
        let d = UIColor(hexString: dark)
        return UIColor { trait in
            trait.userInterfaceStyle == .dark ? d : l
        }
    }
}

extension Color {
    init(hex: String) {
        self.init(UIColor(hexString: hex))
    }
    static func adaptive(light: String, dark: String) -> Color {
        Color(UIColor.adaptive(light: light, dark: dark))
    }
}

// MARK: - Palette

/// Central palette. Dark values come straight from the brand spec (a deep,
/// warm "litter" identity). Light values are a hand-tuned warm-cream
/// companion using the same accent hues, slightly darkened for contrast.
enum AppColor {
    // Backgrounds
    static let background = Color.adaptive(light: "#F7EFE0", dark: "#1A130C")
    static let backgroundAlt = Color.adaptive(light: "#EFE3CE", dark: "#241A11")
    static let backgroundDeep = Color.adaptive(light: "#E5D5BB", dark: "#120D07")

    // Cards
    static let card = Color.adaptive(light: "#FFFBF3", dark: "#271C12")
    static let cardHover = Color.adaptive(light: "#F4EAD8", dark: "#322517")
    static let border = Color.adaptive(light: "#DCC9A8", dark: "#443322")
    static let divider = Color.adaptive(light: "#E7D9BE", dark: "#3A2C1B")

    // Primary — amber / ochre (the litter)
    static let primary = Color.adaptive(light: "#B97C1A", dark: "#D9962E")
    static let primaryActive = Color.adaptive(light: "#9A6512", dark: "#B97C1A")
    static let primaryGlow = Color.adaptive(light: "#D9A23E", dark: "#F0BE5C")

    // Secondary — warm brown
    static let secondary = Color.adaptive(light: "#8A5E2C", dark: "#9A6B35")
    static let secondaryGlow = Color.adaptive(light: "#A8773C", dark: "#C18A4A")

    // Tertiary — green (dry / normal)
    static let tertiary = Color.adaptive(light: "#3F9457", dark: "#5FB372")
    static let tertiaryGlow = Color.adaptive(light: "#5FB372", dark: "#7FCF92")

    // Signal — wet / ammonia (warm orange)
    static let signal = Color.adaptive(light: "#D9531A", dark: "#EE6A2E")
    static let signalGlow = Color.adaptive(light: "#EE6A2E", dark: "#FF8A52")

    // Statuses
    static let ok = Color.adaptive(light: "#3F9457", dark: "#5FB372")        // dry / ok
    static let inProgress = Color.adaptive(light: "#B97C1A", dark: "#D9962E") // in progress
    static let warn = Color.adaptive(light: "#C99400", dark: "#F5B400")       // damp / attention
    static let error = Color.adaptive(light: "#C73237", dark: "#E5484D")      // ammonia / danger

    // Aliases reused by some components
    static let action = signal
    static let actionGlow = signalGlow
    static let cool = tertiary
    static let coolGlow = tertiaryGlow

    // Text
    static let textHeading = Color.adaptive(light: "#3A2A14", dark: "#F2E6D2")
    static let textBody = Color.adaptive(light: "#4A3A22", dark: "#E4D5BC")
    static let textSecondary = Color.adaptive(light: "#6E5A3A", dark: "#C2AC8C")
    static let textInactive = Color.adaptive(light: "#A08A66", dark: "#87745A")

    // On-button text
    static let onPrimary = Color.adaptive(light: "#FFFBF3", dark: "#1A130C")
    static let onSecondary = Color.adaptive(light: "#FFFBF3", dark: "#F0E0C4")
    static let onSignal = Color.white
}

// MARK: - Gradients

enum AppGradient {
    static let primary = LinearGradient(
        gradient: Gradient(colors: [AppColor.primaryGlow, AppColor.primary]),
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let signal = LinearGradient(
        gradient: Gradient(colors: [AppColor.signalGlow, AppColor.signal]),
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let tertiary = LinearGradient(
        gradient: Gradient(colors: [AppColor.tertiaryGlow, AppColor.tertiary]),
        startPoint: .topLeading, endPoint: .bottomTrailing)

    /// dry → attention → ammonia, used by the risk meter.
    static let riskScale = LinearGradient(
        gradient: Gradient(colors: [AppColor.ok, AppColor.warn, AppColor.error]),
        startPoint: .leading, endPoint: .trailing)

    static let appBackground = LinearGradient(
        gradient: Gradient(colors: [AppColor.background, AppColor.backgroundAlt]),
        startPoint: .top, endPoint: .bottom)

    static let splash = LinearGradient(
        gradient: Gradient(colors: [
            Color.adaptive(light: "#EFE3CE", dark: "#120D07"),
            Color.adaptive(light: "#F7EFE0", dark: "#241A11"),
            Color.adaptive(light: "#E5D5BB", dark: "#1A130C")
        ]),
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

// MARK: - Typography

enum AppFont {
    static func heading(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func body(_ size: CGFloat) -> Font { .system(size: size, weight: .medium, design: .rounded) }
    static func mono(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .monospaced) }

    static let largeTitle = Font.system(size: 30, weight: .heavy, design: .rounded)
    static let sectionTitle = Font.system(size: 20, weight: .bold, design: .rounded)
    static let cardTitle = Font.system(size: 17, weight: .bold, design: .rounded)
    static let value = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let caption = Font.system(size: 12, weight: .medium, design: .rounded)
}

// MARK: - Theme mode

enum ThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.fill"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
