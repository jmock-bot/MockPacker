import SwiftUI

#Preview("Design System — Light") {
    StyleGalleryPreview()
        .preferredColorScheme(.light)
}

#Preview("Design System — Dark") {
    StyleGalleryPreview()
        .preferredColorScheme(.dark)
}

#Preview("Design System — Accessibility XXXL") {
    StyleGalleryPreview()
        .environment(\.dynamicTypeSize, .accessibility3)
}

private struct StyleGalleryPreview: View {
    @State private var selectedFilter = "All"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MPSpacing.planeGap) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Maui Beach Week · Kihei, HI")
                        .mpFont(.label)
                        .foregroundStyle(MPColors.inkSoft)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("12")
                            .mpFont(.display, monospacedDigits: true)
                            .foregroundStyle(MPColors.ink)
                        Text("days to go")
                            .mpFont(.body, weight: .semibold)
                            .foregroundStyle(MPColors.inkSoft)
                    }
                }

                MPCard {
                    HStack(spacing: MPSpacing.md) {
                        MPReadinessRing(value: 74)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Trip Readiness")
                                .mpFont(.body, weight: .bold)
                                .foregroundStyle(MPColors.ink)
                            Text("Across packing, shopping, shipping and more")
                                .mpFont(.caption)
                                .foregroundStyle(MPColors.inkSoft)
                        }
                    }
                    MPProgressBar(value: 74, tint: MPColors.success, label: "Packing")
                }

                MPSyncStatusBanner(state: .offline(pendingCount: 3))
                MPSyncStatusBanner(state: .failed(message: "Couldn’t sync packing edits", pendingCount: 2)) {}

                MPCard {
                    MPSectionHeader("Buttons & Chips", actionTitle: "Action →") {}
                    VStack(spacing: MPSpacing.xs) {
                        MPButton("Plan a Trip", systemImage: "plus", variant: .primary, fullWidth: true) {}
                        HStack(spacing: MPSpacing.xs) {
                            MPButton("Secondary", variant: .secondary, fullWidth: true) {}
                            MPButton("Delete", variant: .destructive, fullWidth: true) {}
                        }
                        MPButton("Saving", variant: .primary, fullWidth: true, isLoading: true) {}
                    }
                    HStack(spacing: MPSpacing.xs) {
                        MPChip("Need", tone: .danger)
                        MPChip("Ordered", tone: .warning)
                        MPChip("Delivered", tone: .success)
                        MPChip("Demo", tone: .info)
                        MPMemberChip(name: "Maya", colorHex: "#0e7490")
                    }
                    HStack(spacing: MPSpacing.xs) {
                        ForEach(["All", "To pack", "Packed"], id: \.self) { label in
                            MPFilterChip(label, count: 12, isSelected: selectedFilter == label) {
                                selectedFilter = label
                            }
                        }
                    }
                }

                MPEmptyStateView(
                    systemImage: "suitcase",
                    title: "No trips yet",
                    message: "Plan your first trip, join with an invite code, or load the demo."
                ) {
                    MPButton("Load a demo trip", systemImage: "sparkles", variant: .secondary) {}
                }
            }
            .padding(MPSpacing.gutter)
        }
        .mpCanvasBackground()
    }
}
