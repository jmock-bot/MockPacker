import MockPackerCore
import SwiftUI

/// A named percentage with a bar.
struct ProgressRow: View {
    let title: String
    let percent: Int
    var detail: String?
    var tint = Color.primary

    var body: some View {
        ProgressView(value: Double(percent), total: 100) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                Spacer()
                Text(detail ?? "\(percent)%")
                    .foregroundStyle(tint == .primary ? Color.muted : tint)
                    .monospacedDigit()
            }
        }
        .tint(tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(detail ?? "\(percent) percent")
    }
}

extension View {
    /// The web app's warm page color behind a list.
    func canvasBackground() -> some View {
        scrollContentBackground(.hidden).background(Color.canvas)
    }
}

extension CalendarDay {
    /// "Jan 8"
    var shortText: String { formatted(.dateTime.month(.abbreviated).day()) }
    /// "Friday, Jan 8"
    var longText: String { formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) }
}

extension String {
    /// Turns a stored `HH:mm` time into the reader's clock style, such as "7:00 PM".
    var localClockTime: String {
        let parts = split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2,
              let date = Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: .now)
        else { return self }
        return date.formatted(date: .omitted, time: .shortened)
    }
}
