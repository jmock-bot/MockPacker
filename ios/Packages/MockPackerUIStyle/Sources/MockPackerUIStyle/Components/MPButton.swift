import SwiftUI

/// Visual roles matching `ButtonVariant` in `src/components/ui.tsx`.
/// Only `.primary` carries Plane 3 elevation shadow.
public enum MPButtonVariant: Sendable {
    case primary
    case secondary
    case tertiary
    case destructive
    case success
}

/// Sizes enforcing the 44pt HIG / WCAG touch-target floor on every variant.
public enum MPButtonSize: Sendable, Equatable {
    case sm
    case md
    case lg

    var minHeight: CGFloat {
        switch self {
        case .sm, .md: return MPSpacing.minTouchTarget
        case .lg: return 52
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .sm: return 12
        case .md: return 16
        case .lg: return 20
        }
    }

    var textStyle: MPTextStyle {
        switch self {
        case .sm: return .label
        case .md, .lg: return .body
        }
    }
}

/// Shared interaction contract across MockPacker buttons:
/// - Press scales to `0.98` (disabled when Reduce Motion is active).
/// - Loading swaps the label for a spinner without collapsing button width.
/// - Success shows a confirmation checkmark without reflow.
/// - Disabled keeps readable contrast: muted fill and ink label, no elevation.
public struct MPButtonStyle: ButtonStyle {
    private let variant: MPButtonVariant
    private let size: MPButtonSize
    private let fullWidth: Bool
    private let isLoading: Bool
    private let isSuccess: Bool

    public init(
        variant: MPButtonVariant = .primary,
        size: MPButtonSize = .md,
        fullWidth: Bool = false,
        isLoading: Bool = false,
        isSuccess: Bool = false
    ) {
        self.variant = variant
        self.size = size
        self.fullWidth = fullWidth
        self.isLoading = isLoading
        self.isSuccess = isSuccess
    }

    public func makeBody(configuration: Configuration) -> some View {
        StyledButtonBody(
            configuration: configuration,
            variant: variant,
            size: size,
            fullWidth: fullWidth,
            isLoading: isLoading,
            isSuccess: isSuccess
        )
    }

    private struct StyledButtonBody: View {
        let configuration: Configuration
        let variant: MPButtonVariant
        let size: MPButtonSize
        let fullWidth: Bool
        let isLoading: Bool
        let isSuccess: Bool

        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        private var isBusy: Bool { isLoading || isSuccess }

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)

            ZStack {
                configuration.label
                    .font(size == .sm ? .subheadline.weight(.semibold) : .body.weight(.semibold))
                    .opacity(isBusy ? 0 : 1)

                if isSuccess {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .accessibilityLabel("Done")
                } else if isLoading {
                    ProgressView()
                        .tint(foregroundColor)
                        .accessibilityLabel("Loading")
                }
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, MPSpacing.xs)
            .frame(minHeight: size.minHeight)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background {
                shape.fill(backgroundColor(pressed: configuration.isPressed))
            }
            .overlay {
                if variant == .secondary || !isEnabled {
                    shape.strokeBorder(MPColors.borderStrong, lineWidth: 1)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .shadow(
                color: shadowColor(pressed: configuration.isPressed),
                radius: configuration.isPressed ? 6 : 14,
                x: 0,
                y: configuration.isPressed ? 3 : 8
            )
            .scaleEffect(configuration.isPressed && !reduceMotion && isEnabled ? MPMotion.pressScale : 1.0)
            .animation(MPMotion.pressAnimation(reduceMotion: reduceMotion), value: configuration.isPressed)
        }

        private var foregroundColor: Color {
            guard isEnabled else { return MPColors.inkSoft }
            switch variant {
            case .primary, .destructive, .success:
                return MPColors.onAccent
            case .secondary:
                return MPColors.ink
            case .tertiary:
                return MPColors.inkSoft
            }
        }

        private func backgroundColor(pressed: Bool) -> Color {
            guard isEnabled else { return MPColors.surfaceAlt }
            switch variant {
            case .primary:
                return pressed ? MPColors.accentPressed : MPColors.accent
            case .secondary:
                return pressed ? MPColors.surfaceAlt : MPColors.surface
            case .tertiary:
                return pressed ? MPColors.ink.opacity(0.08) : .clear
            case .destructive:
                return pressed ? MPColors.danger.opacity(0.85) : MPColors.danger
            case .success:
                return pressed ? MPColors.success.opacity(0.85) : MPColors.success
            }
        }

        private func shadowColor(pressed: Bool) -> Color {
            guard variant == .primary, isEnabled else { return .clear }
            return pressed
                ? MPColors.contentShadow(for: colorScheme)
                : MPColors.controlsShadow(for: colorScheme)
        }
    }
}

/// Convenience button wrapper with built-in loading/success states and SF Symbol support.
public struct MPButton: View {
    private let title: String
    private let systemImage: String?
    private let variant: MPButtonVariant
    private let size: MPButtonSize
    private let fullWidth: Bool
    private let isLoading: Bool
    private let isSuccess: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        systemImage: String? = nil,
        variant: MPButtonVariant = .primary,
        size: MPButtonSize = .md,
        fullWidth: Bool = false,
        isLoading: Bool = false,
        isSuccess: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
        self.size = size
        self.fullWidth = fullWidth
        self.isLoading = isLoading
        self.isSuccess = isSuccess
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: MPSpacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .imageScale(.medium)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(size == .sm ? .subheadline.weight(.semibold) : .body.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(
            MPButtonStyle(
                variant: variant,
                size: size,
                fullWidth: fullWidth,
                isLoading: isLoading,
                isSuccess: isSuccess
            )
        )
        .disabled(isLoading || isSuccess)
    }
}
