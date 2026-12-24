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
        let baseFont = resolvedFont()
        let styled = content
            .font(monospacedDigits ? baseFont.monospacedDigit() : baseFont)
            .tracking(trackingValue)
        if style == .display {
            styled
                .minimumScaleFactor(0.75)
        } else {
            styled
        }
    }

    private func resolvedFont() -> Font {
        switch style {
        case .display:
            return .largeTitle.weight(weightOverride ?? .bold)
        case .body:
            return .body.weight(weightOverride ?? .regular)
        case .label:
            return .subheadline.weight(weightOverride ?? .semibold)
        case .caption:
            return .caption.weight(weightOverride ?? .medium)
        }
    }

    private var trackingValue: CGFloat {
        switch style {
        case .display: return -1.2
        case .body: return 0
        case .label: return 0.14
        case .caption: return 0.12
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
