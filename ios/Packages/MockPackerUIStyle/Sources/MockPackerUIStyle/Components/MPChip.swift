import SwiftUI

/// Non-interactive semantic chip tones matching `ChipTone` in `src/components/ui.tsx`.
/// Never uses `MPColors.accent`: chips are read-only metadata, and accent means "tappable".
public enum MPChipTone: Sendable {
    case neutral
    case success
    case warning
    case danger
    case info

    var backgroundColor: Color {
        switch self {
        case .neutral: return MPColors.surfaceAlt
        case .success: return MPColors.success.opacity(0.15)
        case .warning: return MPColors.warning.opacity(0.15)
        case .danger: return MPColors.danger.opacity(0.15)
        case .info: return MPColors.ink.opacity(0.10)
        }
    }

    var foregroundColor: Color {
        switch self {
        case .neutral: return MPColors.ink
        case .success: return MPColors.success
        case .warning: return MPColors.warning
        case .danger: return MPColors.danger
        case .info: return MPColors.ink
        }
    }
}

/// Compact pill badge for statuses, optional flags, dates, and demo markers.
public struct MPChip: View {
    private let text: String
    private let tone: MPChipTone
    private let systemImage: String?

    public init(_ text: String, tone: MPChipTone = .neutral, systemImage: String? = nil) {
        self.text = text
        self.tone = tone
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .mpFont(.caption, weight: .bold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(tone.foregroundColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(tone.backgroundColor))
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Selectable filter chip. Selected uses `MPColors.accent` (tappable control).
public struct MPFilterChip: View {
    private let title: String
    private let count: Int?
    private let isSelected: Bool
    private let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        _ title: String,
        count: Int? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.count = count
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .mpFont(.label)
                    .fixedSize(horizontal: false, vertical: true)
                if let count {
                    Text("\(count)")
                        .mpFont(.caption, weight: .semibold, monospacedDigits: true)
                }
            }
            .foregroundStyle(isSelected ? MPColors.onAccent : MPColors.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: MPSpacing.minTouchTarget)
            .background {
                Capsule()
                    .fill(isSelected ? MPColors.accent : MPColors.surface)
            }
            .overlay {
                Capsule()
                    .strokeBorder(isSelected ? MPColors.accent : MPColors.border, lineWidth: 1)
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(MPMotion.pressAnimation(reduceMotion: reduceMotion), value: isSelected)
    }
}

/// Small colored traveler dot with initials, mirroring `MemberDot` in `src/components/shared.tsx`.
public struct MPMemberDot: View {
    private let name: String
    private let colorHex: String?
    private let size: CGFloat

    public init(name: String, colorHex: String?, size: CGFloat = 28) {
        self.name = name
        self.colorHex = colorHex
        self.size = size
    }

    private var initials: String {
        let parts = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
        if parts.isEmpty { return "?" }
        if parts.count == 1 { return String(parts[0].prefix(1)).uppercased() }
        return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased()
    }

    public var body: some View {
        Circle()
            .fill(MPColors.fromHex(colorHex, fallback: MPColors.inkSoft).opacity(0.22))
            .overlay {
                Circle()
                    .strokeBorder(MPColors.fromHex(colorHex, fallback: MPColors.inkSoft), lineWidth: 1)
            }
            .frame(width: size, height: size)
            .overlay {
                Text(initials)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(MPColors.ink)
                    .accessibilityHidden(true)
            }
            .accessibilityHidden(true)
    }
}

/// Inline traveler chip with color dot + first name, mirroring `MemberChip` on packing rows.
public struct MPMemberChip: View {
    private let name: String
    private let colorHex: String?

    public init(name: String, colorHex: String?) {
        self.name = name
        self.colorHex = colorHex
    }

    public var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(MPColors.fromHex(colorHex, fallback: MPColors.inkSoft))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(name)
                .mpFont(.caption, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(MPColors.ink)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Capsule().fill(MPColors.surfaceAlt))
    }
}
