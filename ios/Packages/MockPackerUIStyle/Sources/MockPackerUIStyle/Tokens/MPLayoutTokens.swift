import SwiftUI

/// 4pt-based spacing scale matching the web token system and Apple HIG touch targets.
public enum MPSpacing: Sendable {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32

    /// Standard screen horizontal gutter (`--gutter: 1rem`).
    public static let gutter: CGFloat = 16
    /// Vertical rhythm between cards and sections (`--plane-gap: 1rem`).
    public static let planeGap: CGFloat = 16
    /// Minimum interactive touch target (44pt HIG / WCAG 2.2).
    public static let minTouchTarget: CGFloat = 44
}

/// Corner radii matching `--radius-sm/md/lg/xl` in `src/index.css`.
public enum MPRadius: Sendable {
    /// Chips, inputs, small controls (`10pt`).
    public static let sm: CGFloat = 10
    /// Buttons, thumbnails, warning banners (`14pt`).
    public static let md: CGFloat = 14
    /// Plane 2 content cards (`20pt`).
    public static let lg: CGFloat = 20
    /// Sheets and modals (`28pt`).
    public static let xl: CGFloat = 28
}

/// Motion timings matching `--dur-press/reveal/surface/transit`.
/// Ease-out only — no bounce, no decorative loops. Only opacity and subtle press scale animate.
public enum MPMotion: Sendable {
    public static let pressDuration: Double = 0.15
    public static let revealDuration: Double = 0.18
    public static let surfaceDuration: Double = 0.24
    public static let transitDuration: Double = 0.30
    public static let pressScale: CGFloat = 0.98

    public static func pressAnimation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: pressDuration)
    }

    public static func revealAnimation(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? 0.08 : revealDuration)
    }

    public static func surfaceAnimation(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? 0.10 : surfaceDuration)
    }
}
