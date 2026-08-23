import Foundation

/// One month's spend in one category.
struct CostBreakdownSegment: Identifiable, Equatable, Sendable {
    let month: Date
    /// `nil` is the honest bucket for a cost nobody categorised. It is rendered as
    /// "Uncategorised" rather than folded into "Other", because those are different
    /// facts: one was chosen, the other was never asked.
    let category: CostCategory?
    let amount: Int
    let recordCount: Int

    var id: String { "\(month.timeIntervalSinceReferenceDate)-\(category?.rawValue ?? "none")" }
    var displayName: String { category?.displayName ?? "Uncategorised" }
}

struct CostBreakdown: Equatable, Sendable {
    let segments: [CostBreakdownSegment]
    let months: [Date]
    /// Categories that actually appear, in a stable order, so the legend does not
    /// list six colours for two kinds of spend.
    let presentCategories: [CostCategory?]
    let total: Int
    let latestRecordDate: Date?

    var isEmpty: Bool { total == 0 }

    func total(for category: CostCategory?) -> Int {
        segments.filter { $0.category == category }.reduce(0) { $0 + $1.amount }
    }
}

@MainActor
enum CostBreakdownPresentation {

    static func breakdown(
        activities: [Activity],
        months: [Date],
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> CostBreakdown {
        let costRecords = activities.filter { FarmAnalytics.costValue(for: $0) > 0 }
        let present = orderedCategories(in: costRecords)

        let segments = months.flatMap { month -> [CostBreakdownSegment] in
            let inMonth = costRecords.filter {
                calendar.isDate($0.date, equalTo: month, toGranularity: .month)
            }
            return present.map { category in
                let matches = inMonth.filter { $0.costCategory == category }
                return CostBreakdownSegment(
                    month: month,
                    category: category,
                    amount: matches.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) },
                    recordCount: matches.count
                )
            }
        }

        return CostBreakdown(
            segments: segments,
            months: months,
            presentCategories: present,
            total: segments.reduce(0) { $0 + $1.amount },
            latestRecordDate: costRecords.map(\.date).max()
        )
    }

    /// Records behind one segment, so a tap on a bar reaches its rows.
    static func records(
        in breakdown: CostBreakdown,
        month: Date,
        category: CostCategory?,
        activities: [Activity],
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> [Activity] {
        activities
            .filter { FarmAnalytics.costValue(for: $0) > 0 }
            .filter { $0.costCategory == category }
            .filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    /// Present categories in the enum's own order, with uncategorised last so the
    /// gap is visible without dominating the legend.
    private static func orderedCategories(in activities: [Activity]) -> [CostCategory?] {
        let used = Set(activities.map(\.costCategory))
        var ordered: [CostCategory?] = CostCategory.allCases.filter { used.contains($0) }
        if used.contains(nil) { ordered.append(nil) }
        return ordered
    }
}
