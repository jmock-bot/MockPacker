import MockPackerCore
import SwiftUI

struct HomeView: View {
    @Environment(TripStore.self) private var store

    var body: some View {
        let trip = store.data.trip
        let readiness = store.readiness

        NavigationStack {
            List {
                Section {
                    Countdown(trip: trip)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))

                Section("Trip readiness") {
                    ProgressRow(title: "Overall", percent: readiness.overall, tint: color(for: readiness.overall))
                        .font(.headline)
                    ProgressRow(title: "Packing", percent: readiness.parts.packing)
                    ProgressRow(title: "Shopping", percent: readiness.parts.shopping)
                    ProgressRow(title: "Shipping", percent: readiness.parts.shipping)
                    ProgressRow(title: "Documents", percent: readiness.parts.documents)
                    ProgressRow(title: "Outfits", percent: readiness.parts.outfits)
                    ProgressRow(title: "Activities", percent: readiness.parts.activityPrep)
                }

                if !readiness.alerts.isEmpty {
                    Section("Needs attention") {
                        ForEach(readiness.alerts, id: \.text) { alert in
                            Label {
                                Text(alert.text)
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(alert.tone == .urgent ? Color.danger : .warning)
                            }
                        }
                    }
                }

                Section {
                    ForEach(readiness.travelers) { traveler in
                        ProgressRow(
                            title: traveler.member.name, percent: traveler.percent,
                            detail: "\(traveler.packed) of \(traveler.total)"
                        )
                    }
                } header: {
                    Text("Who’s packed?")
                } footer: {
                    Text("Sample trip. Changes reset when you close the app.")
                }
            }
            .canvasBackground()
            .navigationTitle("MockPacker")
        }
    }

    private func color(for score: Int) -> Color {
        score >= 80 ? .success : score >= 50 ? .warning : .danger
    }
}

private struct Countdown: View {
    let trip: Trip
    @ScaledMetric(relativeTo: .largeTitle) private var numeralSize = 56

    var body: some View {
        let days = CalendarDay.today().days(until: trip.startDate)

        VStack(alignment: .leading, spacing: 2) {
            Text("\(trip.name) · \(trip.city)")
                .font(.subheadline.weight(.semibold))
            if days > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(days, format: .number)
                        .font(.system(size: numeralSize, weight: .bold))
                        .foregroundStyle(Color.primary)
                    Text(days == 1 ? "day to go" : "days to go")
                        .font(.headline)
                }
            } else {
                Text(days == 0 ? "Today" : "Underway")
                    .font(.system(size: numeralSize, weight: .bold))
                    .foregroundStyle(Color.primary)
            }
            Text("\(trip.startDate.shortText) – \(trip.endDate.shortText)")
                .font(.subheadline)
        }
        .foregroundStyle(Color.muted)
        .accessibilityElement(children: .combine)
    }
}
