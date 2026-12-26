import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// MockPacker's four-tier typography scale, mirroring `tailwind.config.js` and scaling
/// with Dynamic Type using text-style fonts.
///
/// Four sizes only — contrast comes from weight, tracking, and whitespace rather than
/// an arbitrary ladder of intermediate sizes:
/// - `display`: the single dominant numeral or headline on a screen (large title, bold with tight tracking).
/// - `body`: everything you read (17pt default, scales with `.body`).
/// - `label`: controls and metadata with weight (semibold, scales with `.subheadline`).
/// - `caption`: quiet supporting metadata (12pt medium, scales with `.caption`).
public enum MPTextStyle: Sendable {
    case display
    case body
    case label
    case caption
}

public struct MPFontModifier: ViewModifier {
    private let style: MPTextStyle
    private let weightOverride: Font.Weight?
    private let monospacedDigits: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(
        style: MPTextStyle,
        weight: Font.Weight? = nil,
        monospacedDigits: Bool = false
    ) {
        self.style = style
        self.weightOverride = weight
        self.monospacedDigits = monospacedDigits
    }

    public func body(content: Content) -> some View {
        let _ = dynamicTypeSize
        content
            .font(resolvedFont())
            .fixedSize(horizontal: false, vertical: true)
    }

    private func resolvedFont() -> Font {
        #if canImport(UIKit)
        return Font(scaledUIFont())
        #else
        let base: Font
        switch style {
        case .display:
            base = .largeTitle
        case .body:
            base = .body
        case .label:
            base = .subheadline
        case .caption:
            base = .caption
        }
        let weighted = base.weight(weightOverride ?? defaultWeight)
        return monospacedDigits ? weighted.monospacedDigit() : weighted
        #endif
    }

    private var defaultWeight: Font.Weight {
        switch style {
        case .display: return .bold
        case .body: return .regular
        case .label: return .semibold
        case .caption: return .medium
        }
    }

    #if canImport(UIKit)
    private func scaledUIFont() -> UIFont {
        let textStyle: UIFont.TextStyle
        switch style {
        case .display: textStyle = .largeTitle
        case .body: textStyle = .body
        case .label: textStyle = .subheadline
        case .caption: textStyle = .caption1
        }

        let weight = uiWeight(weightOverride ?? defaultWeight)
        let defaultSize: CGFloat
        switch style {
        case .display: defaultSize = 34
        case .body: defaultSize = 17
        case .label: defaultSize = 15
        case .caption: defaultSize = 12
        }
        let base = monospacedDigits
            ? UIFont.monospacedDigitSystemFont(ofSize: defaultSize, weight: weight)
            : UIFont.systemFont(ofSize: defaultSize, weight: weight)
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base)
    }

    private func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }
    #endif
}

public extension View {
    /// Applies one of MockPacker's four Dynamic Type–scaled text tiers.
    func mpFont(
        _ style: MPTextStyle,
        weight: Font.Weight? = nil,
        monospacedDigits: Bool = false
    ) -> some View {
        modifier(MPFontModifier(style: style, weight: weight, monospacedDigits: monospacedDigits))
    }
}
