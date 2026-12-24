import SwiftUI

/// Plane 1 — fixed atmospheric canvas behind scrolling content.
///
/// Mirrors `#canvas` in `src/index.css`: two soft warm radial light sources over the base
/// color (`#F7F2E9` in light mode, `#121211` in dark mode). Never scrolls, never receives
/// taps, and never carries the cool teal accent color.
public struct MPCanvasBackground: View {
    public init() {}

    public var body: some View {
        ZStack {
            MPColors.canvasBase

            GeometryReader { proxy in
                let maxDim = max(proxy.size.width, proxy.size.height)

                ZStack {
                    RadialGradient(
                        colors: [MPColors.canvasGlowA, MPColors.canvasGlowA.opacity(0)],
                        center: UnitPoint(x: 0.06, y: 0.0),
                        startRadius: 0,
                        endRadius: maxDim * 0.68
                    )

                    RadialGradient(
                        colors: [MPColors.canvasGlowB, MPColors.canvasGlowB.opacity(0)],
                        center: UnitPoint(x: 1.0, y: 1.0),
                        startRadius: 0,
                        endRadius: maxDim * 0.62
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

public extension View {
    /// Places MockPacker's fixed Plane 1 warm gradient canvas behind the view.
    func mpCanvasBackground() -> some View {
        background(MPCanvasBackground())
    }
}
