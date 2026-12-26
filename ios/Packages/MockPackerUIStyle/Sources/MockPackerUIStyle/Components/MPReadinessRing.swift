import SwiftUI

/// Circular Trip Readiness ring matching `ReadinessRing` in `src/components/ui.tsx`.
///
/// Thresholds:
/// - `>= 80%` → `MPColors.success`
/// - `50%..<80%` → `MPColors.warning`
/// - `< 50%` → `MPColors.danger`
public struct MPReadinessRing: View {
    private let value: Double
    private let size: CGFloat
    private let lineWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var scaledRingSize: CGFloat = 96

    public init(value: Double, size: CGFloat = 96, lineWidth: CGFloat = 8) {
        self.value = value
        self.size = size
        self.lineWidth = lineWidth
    }

    private var drawnSize: CGFloat {
        min(max(scaledRingSize * (size / 96), size), 168)
    }

    private var clamped: Double {
        min(max(value, 0), 100)
    }

    private var toneColor: Color {
        if clamped >= 80 { return MPColors.success }
        if clamped >= 50 { return MPColors.warning }
        return MPColors.danger
    }

    public var body: some View {
        Group {
            if dynamicTypeSize > .large {
                VStack(spacing: 6) {
                    ring
                    percentLabel
                }
            } else {
                ZStack {
                    ring
                    percentLabel
                }
                .frame(width: drawnSize, height: drawnSize)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Trip readiness")
        .accessibilityValue("\(Int(clamped.rounded())) percent")
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(MPColors.border, lineWidth: lineWidth)
                .accessibilityHidden(true)

            Circle()
                .trim(from: 0, to: clamped / 100)
                .stroke(
                    toneColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(MPMotion.revealAnimation(reduceMotion: reduceMotion), value: clamped)
                .accessibilityHidden(true)
        }
        .frame(width: drawnSize, height: drawnSize)
    }

    private var percentLabel: some View {
        Text("\(Int(clamped.rounded()))%")
            .mpFont(.body, weight: .bold, monospacedDigits: true)
            .foregroundStyle(toneColor)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Horizontal progress capsule matching `ProgressBar` in `src/components/ui.tsx`.
public struct MPProgressBar: View {
    private let value: Double
    private let tint: Color
    private let accessibilityTitle: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        value: Double,
        tint: Color = MPColors.inkSoft,
        label: String = "Progress"
    ) {
        self.value = value
        self.tint = tint
        self.accessibilityTitle = label
    }

    private var clamped: Double {
        min(max(value, 0), 100)
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width * (clamped / 100))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(MPColors.border)
                    .frame(height: 10)
                Capsule()
                    .fill(tint)
                    .frame(width: width, height: 10)
                    .animation(MPMotion.revealAnimation(reduceMotion: reduceMotion), value: clamped)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, minHeight: MPSpacing.minTouchTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityValue("\(Int(clamped.rounded())) percent")
    }
}
