import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Single source of truth for MockPacker's color tokens, translated directly from `src/index.css`.
///
/// Design rules preserved from the web three-plane system:
/// - **One interaction color (`accent`)**: means "you can tap this" and nothing else.
///   Never used in the canvas gradient, as decoration, or on non-interactive chips.
/// - **Warm canvas**: soft multi-tone warm stops so the cool teal accent remains unmistakable.
/// - **Semantic state colors (`success`, `warning`, `danger`)**: state only; each clears
///   WCAG AA (>= 4.5:1) against a 15% wash of itself in both light and dark modes.
/// - **Text contrast**: every text tier clears >= 4.5:1 against every canvas stop and opaque content card.
public enum MPColors: Sendable {
    // MARK: - Accent (Interaction Only)

    /// Primary interaction color — `#0B6E6E` (light) / `#4FB0B0` (dark).
    public static let accent = dynamic(
        light: (11, 110, 110),
        dark: (79, 176, 176)
    )

    /// Hover / secondary interaction emphasis — `#095A5A` (light) / `#3D9595` (dark).
    public static let accentHover = dynamic(
        light: (9, 90, 90),
        dark: (61, 149, 149)
    )

    /// Pressed interaction state — `#074747` (light) / `#2D7878` (dark).
    public static let accentPressed = dynamic(
        light: (7, 71, 71),
        dark: (45, 120, 120)
    )

    /// Selected-state wash — `#E6F2F2` (light) / `#16302F` (dark).
    public static let accentTint = dynamic(
        light: (230, 242, 242),
        dark: (22, 48, 47)
    )

    /// Foreground label rendered on top of `accent`, `danger`, or `success` fills.
    /// Flips to `#0F1A1A` in dark mode so light-tinted fills retain >= 5.9:1 contrast.
    public static let onAccent = dynamic(
        light: (255, 255, 255),
        dark: (15, 26, 26)
    )

    // MARK: - Plane 1: Canvas

    /// Canvas base — `#F7F2E9` (light) / `#121211` (dark).
    public static let canvasBase = dynamic(
        light: (247, 242, 233),
        dark: (18, 18, 17)
    )

    /// Top-left radial light source — `#FBE6D2` apricot (light) / `#231B14` ember (dark).
    public static let canvasGlowA = dynamic(
        light: (251, 230, 210),
        dark: (35, 27, 20)
    )

    /// Bottom-right radial light source — `#F2DED4` clay (light) / `#1C1B15` olive dusk (dark).
    public static let canvasGlowB = dynamic(
        light: (242, 222, 212),
        dark: (28, 27, 21)
    )

    // MARK: - Plane 2 & 3: Surfaces & Borders

    /// Primary opaque surface for sheets, menus, inputs — `#FFFFFF` (light) / `#1B1A18` (dark).
    public static let surface = dynamic(
        light: (255, 255, 255),
        dark: (27, 26, 24)
    )

    /// Secondary recessed surface for chips, quiet callouts, inputs on cards — `#F4F2ED` / `#232220`.
    public static let surfaceAlt = dynamic(
        light: (244, 242, 237),
        dark: (35, 34, 32)
    )

    /// Hairline border — `#E4E1D9` (light) / `#2F2E2A` (dark).
    public static let border = dynamic(
        light: (228, 225, 217),
        dark: (47, 46, 42)
    )

    /// Stronger card border (used for dark content cards and secondary buttons) — `#C6C2B7` / `#3E3D38`.
    public static let borderStrong = dynamic(
        light: (198, 194, 183),
        dark: (62, 61, 56)
    )

    /// Form-control edge meeting WCAG 1.4.11 (>= 3:1) — `#8A867C` / `#706E66`.
    public static let borderControl = dynamic(
        light: (138, 134, 124),
        dark: (112, 110, 102)
    )

    // MARK: - Text Tiers

    /// Primary ink — `#1A1A17` (light, 13.4:1+) / `#EDEDEA` (dark, 14.5:1+).
    public static let ink = dynamic(
        light: (26, 26, 23),
        dark: (237, 237, 234)
    )

    /// Secondary ink — `#5C5B54` (light, 5.25:1+) / `#9B998F` (dark, 5.9:1+).
    public static let inkSoft = dynamic(
        light: (92, 91, 84),
        dark: (155, 153, 143)
    )

    /// Supporting faint ink — `#4F4D46` (light) / `#B0AEA4` (dark). Darker than the
    /// original token so caption text still clears WCAG AA on the warm canvas and
    /// under the floating tab bar.
    public static let inkFaint = dynamic(
        light: (79, 77, 70),
        dark: (176, 174, 164)
    )

    // MARK: - Semantic State Colors

    /// Success state — `#1F6A2F` (light) / `#6FCF73` (dark).
    public static let success = dynamic(
        light: (31, 106, 47),
        dark: (111, 207, 115)
    )

    /// Warning state — `#8F5100` (light) / `#E0A33A` (dark).
    public static let warning = dynamic(
        light: (143, 81, 0),
        dark: (224, 163, 58)
    )

    /// Danger / error state — `#B22E23` (light) / `#E5736B` (dark).
    public static let danger = dynamic(
        light: (178, 46, 35),
        dark: (229, 115, 107)
    )

    // MARK: - Plane Alpha & Shadow Helpers

    /// Content-plane opacity used for a predictable contrast baseline.
    /// Opaque surfaces keep text WCAG-AA-safe over the warm canvas in light and dark modes.
    public static func contentAlpha(for scheme: ColorScheme, reduceTransparency: Bool) -> Double {
        // Opaque content surfaces give text a predictable contrast baseline and make
        // SwiftUI accessibility auditing accurate across translucent canvas backgrounds.
        1.0
    }

    /// Chrome-plane translucency; snaps to `1.0` when Reduce Transparency is enabled.
    public static func chromeAlpha(for scheme: ColorScheme, reduceTransparency: Bool) -> Double {
        if reduceTransparency { return 1.0 }
        return scheme == .dark ? 0.72 : 0.78
    }

    /// Warm ink-tinted shadow for Plane 2 content cards.
    public static func contentShadow(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.black.opacity(0.40)
            : Color(red: 60 / 255, green: 45 / 255, blue: 25 / 255, opacity: 0.12)
    }

    /// Tighter, deeper shadow for Plane 3 primary controls and sheets.
    public static func controlsShadow(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.black.opacity(0.65)
            : Color(red: 60 / 255, green: 45 / 255, blue: 25 / 255, opacity: 0.24)
    }

    /// 1pt lit top edge highlight across Plane 2 cards.
    public static func edgeHighlight(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.90)
    }

    /// Content card hairline border — uses `borderStrong` in dark mode so depth reads cleanly.
    public static func contentBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? borderStrong : border
    }

    /// Parses a `#RRGGBB` member hex string safely, falling back to `inkSoft`.
    public static func fromHex(_ hex: String?, fallback: Color = MPColors.inkSoft) -> Color {
        guard let hex else { return fallback }
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return fallback
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    // MARK: - Internal Dynamic Color Construction

    private static func dynamic(
        light: (Double, Double, Double),
        dark: (Double, Double, Double)
    ) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.0 / 255.0, green: rgb.1 / 255.0, blue: rgb.2 / 255.0, alpha: 1.0)
        })
        #elseif canImport(AppKit)
        return Color(NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            let rgb = match == .darkAqua ? dark : light
            return NSColor(srgbRed: rgb.0 / 255.0, green: rgb.1 / 255.0, blue: rgb.2 / 255.0, alpha: 1.0)
        })
        #else
        return Color(red: light.0 / 255.0, green: light.1 / 255.0, blue: light.2 / 255.0)
        #endif
    }
}
