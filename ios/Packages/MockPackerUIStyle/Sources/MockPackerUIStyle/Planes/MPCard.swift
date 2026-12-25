import SwiftUI

/// Plane 2 content container mirroring `Card` in `src/components/ui.tsx`.
///
/// - Default (`quiet == false`): translucent lifted card with hairline border, warm diffuse
///   shadow, 1pt top highlight, and optional 3pt identity/status top rule (`edgeColor`).
/// - Quiet (`quiet == true`): hairline top divider only (no background or shadow) so secondary
///   sections do not turn a screen into a stack of identical cards.
public struct MPCard<Content: View>: View {
    private let quiet: Bool
    private let edgeColor: Color?
    private let padding: CGFloat
    private let content: Content

    public init(
        quiet: Bool = false,
        edgeColor: Color? = nil,
        padding: CGFloat = MPSpacing.lg,
        @ViewBuilder content: () -> Content
    ) {
        self.quiet = quiet
        self.edgeColor = edgeColor
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        if quiet {
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, MPSpacing.lg)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(MPColors.border)
                    .frame(height: 1)
            }
        } else {
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .mpContentSurface(cornerRadius: MPRadius.lg, topEdgeColor: edgeColor)
        }
    }
}

/// Interactive Plane 2 card button style for tappable rows such as recommended actions
/// or the "start a trip from a group chat" promo banner.
public struct MPCardButtonStyle: ButtonStyle {
    private let cornerRadius: CGFloat
    private let padding: EdgeInsets

    public init(
        cornerRadius: CGFloat = MPRadius.lg,
        padding: EdgeInsets = EdgeInsets(
            top: MPSpacing.sm,
            leading: MPSpacing.md,
            bottom: MPSpacing.sm,
            trailing: MPSpacing.md
        )
    ) {
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func makeBody(configuration: Configuration) -> some View {
        CardBody(
            configuration: configuration,
            cornerRadius: cornerRadius,
            padding: padding
        )
    }

    private struct CardBody: View {
        let configuration: Configuration
        let cornerRadius: CGFloat
        let padding: EdgeInsets

        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(padding)
                .mpContentSurface(cornerRadius: cornerRadius)
                .scaleEffect(configuration.isPressed && !reduceMotion ? MPMotion.pressScale : 1.0)
                .opacity(configuration.isPressed ? 0.94 : 1.0)
                .foregroundStyle(isEnabled ? MPColors.ink : MPColors.inkSoft)
                .animation(MPMotion.pressAnimation(reduceMotion: reduceMotion), value: configuration.isPressed)
        }
    }
}
