import MockPackerCore
import SwiftUI

struct DaysView: View {
    @Environment(TripStore.self) private var store

    var body: some View {
        let data = store.data

        NavigationStack {
            List {
                Section {
                    ForEach(data.trip.startDate.through(data.trip.endDate)) { day in
                        NavigationLink(value: day) {
                            DayRow(day: day, data: data)
                        }
                    }
                } footer: {
                    Text("Sample weather, not a live forecast.")
                }
            }
            .canvasBackground()
            .navigationTitle("Daily plans")
            .navigationDestination(for: CalendarDay.self) { DayDetailView(day: $0, data: data) }
        }
    }
}

private struct DayRow: View {
    let day: CalendarDay
    let data: TripData

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(day.longText)
                .font(.headline)
            if let theme = data.themes.first(where: { $0.date == day }) {
                Text("Theme: \(theme.name)")
                    .font(.subheadline.weight(.semibold))
            }
            ForEach(data.activities.filter { $0.date == day }) { activity in
                Text([activity.startTime?.localClockTime, activity.name].compactMap(\.self).joined(separator: " · "))
                    .foregroundStyle(Color.muted)
            }
            if let weather = data.weather.first(where: { $0.date == day }), let low = weather.tMin, let high = weather.tMax {
                Text("\(low, format: .number.precision(.fractionLength(0)))–\(high, format: .number.precision(.fractionLength(0)))°F · \(Int(weather.precipProb ?? 0))% rain")
                    .font(.footnote)
                    .foregroundStyle(Color.muted)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct DayDetailView: View {
    let day: CalendarDay
    let data: TripData

    var body: some View {
        let activities = data.activities.filter { $0.date == day }
        let chosen = data.outfits.filter { $0.date == day && $0.chosen }
        let me = data.members.first { $0.role == .owner }
        let advice = recommendOutfit(
            weather: data.weather.first { $0.date == day },
            activities: activities,
            theme: data.themes.first { $0.date == day },
            otherOutfits: data.outfits.filter { $0.memberId == me?.id && $0.date != day }
        )

        List {
            Section("What to wear") {
                Text(advice.headline).font(.headline)
                ForEach(advice.pieces, id: \.self) { Text($0) }
                ForEach(advice.notes, id: \.self) {
                    Text($0).font(.footnote).foregroundStyle(Color.muted)
                }
            }
            Section("Plans") {
                if activities.isEmpty {
                    Text("Free day, no plans yet").foregroundStyle(Color.muted)
                }
                ForEach(activities) { activity in
                    DetailRow(
                        title: activity.name,
                        detail: [activity.startTime?.localClockTime, activity.location, activity.dressCode?.capitalized]
                            .compactMap(\.self).joined(separator: " · ")
                    )
                }
            }
            if !chosen.isEmpty {
                Section("Outfits chosen") {
                    ForEach(chosen) { outfit in
                        DetailRow(
                            title: "\(data.members.first { $0.id == outfit.memberId }?.name ?? "Traveler"): \(outfit.title)",
                            detail: outfit.pieces.joined(separator: ", ")
                        )
                    }
                }
            }
        }
        .canvasBackground()
        .navigationTitle(day.longText)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct DetailRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.footnote).foregroundStyle(Color.muted)
        }
    }
}
