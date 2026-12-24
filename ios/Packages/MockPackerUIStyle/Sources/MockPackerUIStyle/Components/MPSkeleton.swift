import SwiftUI

/// Breathing skeleton block (opacity-only pulse; static when Reduce Motion is enabled).
public struct MPSkeletonBlock: View {
    private let width: CGFloat?
    private let height: CGFloat
    private let cornerRadius: CGFloat

    @State private var dimmed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        width: CGFloat? = nil,
        height: CGFloat = 14,
        cornerRadius: CGFloat = MPRadius.sm
    ) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(MPColors.border)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .frame(width: width, height: height)
            .opacity(dimmed ? 0.55 : 1.0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                    dimmed = true
                }
            }
            .accessibilityHidden(true)
    }
}

/// Generic card skeleton matching `SkeletonCard` in `src/components/ui.tsx`.
public struct MPSkeletonCard: View {
    public init() {}

    public var body: some View {
        MPCard {
            MPSkeletonBlock(width: 140, height: 16)
            MPSkeletonBlock(height: 12)
            MPSkeletonBlock(width: 210, height: 12)
        }
    }
}

/// Shape-matched skeleton for the Home Readiness dashboard so layout does not jump on load.
public struct MPSkeletonHomeView: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: MPSpacing.planeGap) {
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                MPSkeletonBlock(width: 160, height: 14)
                MPSkeletonBlock(width: 140, height: 48, cornerRadius: MPRadius.md)
                MPSkeletonBlock(width: 120, height: 14)
            }
            .padding(.top, MPSpacing.xs)

            MPCard {
                HStack(spacing: MPSpacing.md) {
                    Circle()
                        .fill(MPColors.border)
                        .frame(width: 96, height: 96)
                    VStack(alignment: .leading, spacing: MPSpacing.xs) {
                        MPSkeletonBlock(width: 128, height: 16)
                        MPSkeletonBlock(width: 180, height: 12)
                    }
                }
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 130), spacing: MPSpacing.md)],
                    spacing: MPSpacing.sm
                ) {
                    ForEach(0..<6, id: \.self) { _ in
                        VStack(alignment: .leading, spacing: 6) {
                            MPSkeletonBlock(height: 12)
                            MPSkeletonBlock(height: 10, cornerRadius: 5)
                        }
                    }
                }
            }

            MPSkeletonCard()
            MPSkeletonCard()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading trip dashboard")
    }
}

/// Shape-matched skeleton for Trips list and Packing checklist screens.
public struct MPSkeletonListView: View {
    private let label: String
    private let cardCount: Int

    public init(label: String = "Loading", cardCount: Int = 3) {
        self.label = label
        self.cardCount = cardCount
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: MPSpacing.planeGap) {
            VStack(alignment: .leading, spacing: MPSpacing.sm) {
                MPSkeletonBlock(width: 110, height: 14)
                MPSkeletonBlock(width: 160, height: 44, cornerRadius: MPRadius.md)
            }
            .padding(.top, MPSpacing.xs)

            ForEach(0..<cardCount, id: \.self) { _ in
                MPSkeletonCard()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}
