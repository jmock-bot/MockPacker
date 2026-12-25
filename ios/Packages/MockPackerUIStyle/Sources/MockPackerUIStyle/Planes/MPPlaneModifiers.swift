import SwiftUI

/// Plane 2 — lifted, softly translucent content surface with a 1pt lit top edge
/// and warm diffuse elevation. Snaps to opaque when Reduce Transparency is enabled.
public struct MPContentSurfaceModifier: ViewModifier {
    private let cornerRadius: CGFloat
    private let topEdgeColor: Color?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(cornerRadius: CGFloat = MPRadius.lg, topEdgeColor: Color? = nil) {
        self.cornerRadius = cornerRadius
        self.topEdgeColor = topEdgeColor
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let alpha = MPColors.contentAlpha(for: colorScheme, reduceTransparency: reduceTransparency)

        content
            .background {
                shape
                    .fill(MPColors.surface.opacity(alpha))
            }
            .overlay(alignment: .top) {
                if let topEdgeColor {
                    Rectangle()
                        .fill(topEdgeColor)
                        .frame(height: 3)
                } else {
                    Rectangle()
                        .fill(MPColors.edgeHighlight(for: colorScheme))
                        .frame(height: 1)
                }
            }
            .clipShape(shape)
            .overlay {
                shape
                    .strokeBorder(MPColors.contentBorder(for: colorScheme), lineWidth: 1)
            }
            .shadow(
                color: MPColors.contentShadow(for: colorScheme),
                radius: colorScheme == .dark ? 3 : 12,
                x: 0,
                y: colorScheme == .dark ? 1 : 6
            )
    }
}

/// Plane 3 — blurred chrome surface for headers, bottom bars, and floating trays.
/// Drops blur and uses an opaque surface when Reduce Transparency is enabled.
public struct MPChromeSurfaceModifier: ViewModifier {
    private let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(cornerRadius: CGFloat = 0) {
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let alpha = MPColors.chromeAlpha(for: colorScheme, reduceTransparency: reduceTransparency)

        content
            .background {
                if reduceTransparency {
                    shape.fill(MPColors.surface)
                } else {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.fill(MPColors.surface.opacity(alpha * 0.65)))
                }
            }
            .clipShape(shape)
    }
}

public extension View {
    /// Applies Plane 2 content card styling (translucent lifted surface, hairline border, warm shadow).
    func mpContentSurface(cornerRadius: CGFloat = MPRadius.lg, topEdgeColor: Color? = nil) -> some View {
        modifier(MPContentSurfaceModifier(cornerRadius: cornerRadius, topEdgeColor: topEdgeColor))
    }

    /// Applies Plane 3 chrome styling (translucent blur that respects Reduce Transparency).
    func mpChromeSurface(cornerRadius: CGFloat = 0) -> some View {
        modifier(MPChromeSurfaceModifier(cornerRadius: cornerRadius))
    }

    /// Keeps scrolling content above the floating tab bar so labels stay fully visible.
    func mpClearFloatingTabBar() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: 108)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    /// Extra scrollable space so the last labels can move above the floating tab bar.
    func mpTabBarScrollClearance() -> some View {
        padding(.bottom, 108)
    }
}
