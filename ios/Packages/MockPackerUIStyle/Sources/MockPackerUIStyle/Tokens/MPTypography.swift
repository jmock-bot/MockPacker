import SwiftUI

/// MockPacker's four-tier typography scale, mirroring `tailwind.config.js` and scaling
/// with Dynamic Type via `@ScaledMetric`.
///
/// Four sizes only — contrast comes from weight, tracking, and whitespace rather than
/// an arbitrary ladder of intermediate sizes:
/// - `display`: the single dominant numeral or headline on a screen (48pt bold, tight tracking).
/// - `body`: everything you read (17pt default, scales with `.body`).
/// - `label`: controls and metadata with weight (14pt semibold, scales with `.subheadline`).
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

    @ScaledMetric(relativeTo: .largeTitle) private var displaySize: CGFloat = 48
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 17
    @ScaledMetric(relativeTo: .subheadline) private var labelSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption) private var captionSize: CGFloat = 12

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
            return .system(size: min(displaySize, 64), weight: weightOverride ?? .bold, design: .default)
        case .body:
            return .system(size: bodySize, weight: weightOverride ?? .regular, design: .default)
        case .label:
            return .system(size: labelSize, weight: weightOverride ?? .semibold, design: .default)
        case .caption:
            return .system(size: captionSize, weight: weightOverride ?? .medium, design: .default)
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
