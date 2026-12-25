import SwiftUI

/// Tone for inline status and alert banners.
public enum MPBannerTone: Sendable {
    case warning
    case danger
    case info

    var foregroundColor: Color {
        switch self {
        case .warning: return MPColors.warning
        case .danger: return MPColors.danger
        case .info: return MPColors.inkSoft
        }
    }

    var backgroundColor: Color {
        switch self {
        case .warning: return MPColors.warning.opacity(0.10)
        case .danger: return MPColors.danger.opacity(0.10)
        case .info: return MPColors.surfaceAlt
        }
    }

    var borderColor: Color {
        switch self {
        case .warning: return MPColors.warning.opacity(0.25)
        case .danger: return MPColors.danger.opacity(0.25)
        case .info: return MPColors.border
        }
    }

    var defaultIcon: String {
        switch self {
        case .warning: return "exclamationmark.triangle.fill"
        case .danger: return "exclamationmark.octagon.fill"
        case .info: return "info.circle.fill"
        }
    }
}

/// Inline alert or warning banner matching `Warning` in `src/components/ui.tsx`.
public struct MPWarningBanner: View {
    private let message: String
    private let tone: MPBannerTone
    private let systemImage: String?
    private let actionTitle: String?
    private let onAction: (() -> Void)?

    public init(
        _ message: String,
        tone: MPBannerTone = .warning,
        systemImage: String? = nil,
        actionTitle: String? = nil,
        onAction: (() -> Void)? = nil
    ) {
        self.message = message
        self.tone = tone
        self.systemImage = systemImage
        self.actionTitle = actionTitle
        self.onAction = onAction
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
        HStack(alignment: .center, spacing: MPSpacing.sm) {
            Image(systemName: systemImage ?? tone.defaultIcon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tone.foregroundColor)
                .accessibilityHidden(true)

            Text(message)
                .mpFont(.body)
                .foregroundStyle(tone.foregroundColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            if let actionTitle, let onAction {
                Button(actionTitle, action: onAction)
                    .mpFont(.label, weight: .bold)
                    .foregroundStyle(MPColors.accent)
                    .frame(minHeight: MPSpacing.minTouchTarget)
                    .padding(.horizontal, MPSpacing.xs)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(shape.fill(tone.backgroundColor))
        .overlay(shape.strokeBorder(tone.borderColor, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// Visible connectivity & synchronization banner for offline, pending-sync, and failed-sync states.
public enum MPSyncVisualState: Equatable, Sendable {
    case synced
    case offline(pendingCount: Int)
    case syncing(pendingCount: Int)
    case failed(message: String, pendingCount: Int)

    public var isVisible: Bool {
        if case .synced = self { return false }
        return true
    }
}

/// Surfaces offline, queued local edits, or sync failures consistently across primary screens.
public struct MPSyncStatusBanner: View {
    private let state: MPSyncVisualState
    private let onRetry: (() -> Void)?

    public init(state: MPSyncVisualState, onRetry: (() -> Void)? = nil) {
        self.state = state
        self.onRetry = onRetry
    }

    public var body: some View {
        switch state {
        case .synced:
            EmptyView()

        case .offline(let pendingCount):
            let suffix = pendingCount > 0
                ? " · \(pendingCount) change\(pendingCount == 1 ? "" : "s") queued to sync."
                : " — showing the latest saved data."
            MPWarningBanner(
                "You’re offline\(suffix)",
                tone: .warning,
                systemImage: "wifi.slash"
            )

        case .syncing(let pendingCount):
            let label = pendingCount > 0
                ? "Syncing \(pendingCount) pending change\(pendingCount == 1 ? "" : "s")…"
                : "Syncing latest trip updates…"
            let shape = RoundedRectangle(cornerRadius: MPRadius.md, style: .continuous)
            HStack(spacing: MPSpacing.sm) {
                ProgressView()
                    .tint(MPColors.inkSoft)
                Text(label)
                    .mpFont(.label)
                    .foregroundStyle(MPColors.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(shape.fill(MPColors.surfaceAlt))
            .overlay(shape.strokeBorder(MPColors.border, lineWidth: 1))

        case .failed(let message, let pendingCount):
            let pendingNote = pendingCount > 0
                ? " (\(pendingCount) unsynced)"
                : ""
            MPWarningBanner(
                "\(message)\(pendingNote)",
                tone: .danger,
                systemImage: "exclamationmark.icloud.fill",
                actionTitle: onRetry != nil ? "Retry" : nil,
                onAction: onRetry
            )
        }
    }
}

/// Section header with optional trailing tappable accent link.
public struct MPSectionHeader: View {
    private let title: String
    private let actionTitle: String?
    private let onAction: (() -> Void)?

    public init(
        _ title: String,
        actionTitle: String? = nil,
        onAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.actionTitle = actionTitle
        self.onAction = onAction
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MPSpacing.sm) {
            Text(title)
                .mpFont(.body, weight: .semibold)
                .foregroundStyle(MPColors.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: MPSpacing.xs)

            if let actionTitle, let onAction {
                Button(action: onAction) {
                    Text(actionTitle)
                        .mpFont(.label, weight: .semibold)
                        .foregroundStyle(MPColors.accent)
                        .padding(.horizontal, MPSpacing.xs)
                        .frame(minWidth: MPSpacing.minTouchTarget, minHeight: MPSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Centered empty state on a Plane 2 card with a soft circular icon halo, mirroring `EmptyState`.
public struct MPEmptyStateView<ActionContent: View>: View {
    private let systemImage: String
    private let title: String
    private let message: String?
    private let actionContent: ActionContent

    public init(
        systemImage: String,
        title: String,
        message: String? = nil,
        @ViewBuilder action: () -> ActionContent
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actionContent = action()
    }

    public var body: some View {
        VStack(spacing: MPSpacing.sm) {
            ZStack {
                Circle()
                    .fill(MPColors.surfaceAlt)
                    .frame(width: 64, height: 64)
                Image(systemName: systemImage)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(MPColors.inkSoft)
            }
            .accessibilityHidden(true)

            Text(title)
                .mpFont(.body, weight: .bold)
                .foregroundStyle(MPColors.ink)
                .multilineTextAlignment(.center)

            if let message {
                Text(message)
                    .mpFont(.body)
                    .foregroundStyle(MPColors.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
            }

            actionContent
                .padding(.top, MPSpacing.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, MPSpacing.xl)
        .padding(.vertical, 40)
        .mpContentSurface(cornerRadius: MPRadius.lg)
    }
}

public extension MPEmptyStateView where ActionContent == EmptyView {
    init(systemImage: String, title: String, message: String? = nil) {
        self.init(systemImage: systemImage, title: title, message: message) {
            EmptyView()
        }
    }
}
