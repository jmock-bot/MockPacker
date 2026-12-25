import SwiftUI

/// MockPacker's four-tier typography scale, mirroring `tailwind.config.js` and scaling
/// with Dynamic Type using semantic SwiftUI fonts.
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
        content
            .font(resolvedFont())
            .modifier(MPMonospacedDigitsModifier(enabled: monospacedDigits))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func resolvedFont() -> Font {
        // SwiftUI text styles keep Dynamic Type. Font.system(textStyle:weight:)
        // still snapshots a descriptor the accessibility audit treats as fixed.
        textStyle.weight(weightOverride ?? defaultWeight)
    }

    private var textStyle: Font {
        switch style {
        case .display: return .largeTitle
        case .body: return .body
        case .label: return .subheadline
        case .caption: return .caption
        }
    }

    private var defaultWeight: Font.Weight {
        switch style {
        case .display: return .bold
        case .body: return .regular
        case .label: return .semibold
        case .caption: return .medium
        }
    }
}

private struct MPMonospacedDigitsModifier: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.monospacedDigit()
        } else {
            content
        }
    }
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
