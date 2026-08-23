import Foundation

/// One watched observation and what has happened since.
///
/// The worm flow is one event seen three ways: the observation is a record, the
/// treatment bought because of it is a cost linked to that record, and the pair is
/// what makes "we saw it, we treated it, it cost this" true rather than assembled.
struct PestWatchItem: Identifiable, Equatable, Sendable {
    let observationID: UUID
    let category: ObservationCategory
    let date: Date
    let notes: String?
    let blockLabel: String?
    /// Records that explicitly point back at this observation.
    let treatmentIDs: [UUID]
    let treatmentCost: Int
    /// A later observation in the same category — the follow-up look that resolves it.
    let resolvedOn: Date?
    let daysSince: Int

    var id: UUID { observationID }
    var isResolved: Bool { resolvedOn != nil }
    var hasTreatment: Bool { !treatmentIDs.isEmpty }
}

struct PestWatch: Equatable, Sendable {
    let open: [PestWatchItem]
    let resolved: [PestWatchItem]
    let latestRecordDate: Date?

    var isEmpty: Bool { open.isEmpty && resolved.isEmpty }
}

/// One cell of the month × category heat strip.
struct ObservationSeasonalityCell: Identifiable, Equatable, Sendable {
    /// 1–12.
    let month: Int
    let category: ObservationCategory
    let count: Int

    var id: String { "\(month)-\(category.rawValue)" }
}

struct ObservationSeasonality: Equatable, Sendable {
    let cells: [ObservationSeasonalityCell]
    let categories: [ObservationCategory]
    let maximumCount: Int
    /// How many distinct years the strip folds together, so the module can say so
    /// rather than implying twelve months of one year.
    let yearsCovered: Int
    let latestRecordDate: Date?

    var isEmpty: Bool { maximumCount == 0 }

    func count(month: Int, category: ObservationCategory) -> Int {
        cells.first { $0.month == month && $0.category == category }?.count ?? 0
    }

    /// 0…1 for shading. Intensity is a share of the busiest cell, not an absolute,
    /// so a quiet farm's strip is still readable.
    func intensity(month: Int, category: ObservationCategory) -> Double {
        guard maximumCount > 0 else { return 0 }
        return Double(count(month: month, category: category)) / Double(maximumCount)
    }
}

@MainActor
enum ObservationPresentation {

    /// An observation is watched until a later observation in the same category
    /// says someone looked again.
    static func pestWatch(
        activities: [Activity],
        blocks: [Block] = [],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> PestWatch {
        let observations = activities
            .filter { $0.activityType == .observation && $0.date <= asOf }
            .filter { $0.observationCategory?.isWatched == true }
            .sorted { $0.date > $1.date }

        let blockLabels = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, $0.label) })
        let linksByObservation = Dictionary(
            grouping: activities.filter { $0.linkedActivityID != nil },
            by: { $0.linkedActivityID! }
        )

        var items: [PestWatchItem] = []
        for observation in observations {
            guard let category = observation.observationCategory else { continue }
            let follow = observations.first {
                $0.observationCategory == category
                    && $0.date > observation.date
                    && $0.id != observation.id
            }
            let treatments = linksByObservation[observation.id] ?? []
            items.append(
                PestWatchItem(
                    observationID: observation.id,
                    category: category,
                    date: observation.date,
                    notes: SekebunText.withoutFixtureTag(observation.notes),
                    blockLabel: observation.blockID.flatMap { blockLabels[$0] },
                    treatmentIDs: treatments.map(\.id),
                    treatmentCost: treatments.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) },
                    resolvedOn: follow?.date,
                    daysSince: days(from: observation.date, to: asOf, calendar: calendar)
                )
            )
        }

        return PestWatch(
            open: items.filter { !$0.isResolved },
            resolved: items.filter(\.isResolved),
            latestRecordDate: observations.first?.date
        )
    }

    /// Twelve months by category, folding every recorded year together — the point
    /// is which *months* carry which trouble, not which year it was.
    static func seasonality(
        activities: [Activity],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> ObservationSeasonality {
        let observations = activities.filter {
            $0.activityType == .observation && $0.date <= asOf && $0.observationCategory != nil
        }
        let categories = ObservationCategory.allCases.filter { category in
            observations.contains { $0.observationCategory == category }
        }

        var cells: [ObservationSeasonalityCell] = []
        for category in categories {
            for month in 1...12 {
                let count = observations.filter {
                    $0.observationCategory == category
                        && calendar.component(.month, from: $0.date) == month
                }.count
                cells.append(
                    ObservationSeasonalityCell(month: month, category: category, count: count)
                )
            }
        }

        let years = Set(observations.map { calendar.component(.year, from: $0.date) })
        return ObservationSeasonality(
            cells: cells,
            categories: categories,
            maximumCount: cells.map(\.count).max() ?? 0,
            yearsCovered: years.count,
            latestRecordDate: observations.map(\.date).max()
        )
    }

    private static func days(from earlier: Date, to later: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: earlier),
            to: calendar.startOfDay(for: later)
        ).day ?? 0
    }
}
