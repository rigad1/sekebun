import Foundation

/// A date that matters, and what has gone in before it arrives.
///
/// Generalizes the durian investment story: a countdown to the crop's expected first
/// production, the money invested to date, and how many trees are actually standing.
/// The countdown is only drawn when the estimate exists — a missing estimate says so
/// rather than inventing a position on a bar.
struct MilestoneSummary: Equatable, Sendable {
    let title: String
    let targetDate: Date?
    let firstRecordDate: Date?
    let daysRemaining: Int?
    /// 0…1 between the first record and the target. `nil` when either end is missing.
    let progress: Double?
    let investedToDate: Int
    let treesPlanted: Int?
    let treesLost: Int
    let treesReplaced: Int
    let latestRecordDate: Date?

    var hasTarget: Bool { targetDate != nil }

    var treesStanding: Int? {
        guard let treesPlanted else { return nil }
        return max(0, treesPlanted - treesLost + treesReplaced)
    }
}

@MainActor
enum MilestonePresentation {

    static func summary(
        crop: Crop,
        activities: [Activity],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> MilestoneSummary {
        let scoped = activities.filter { $0.date <= asOf }
        let firstRecord = scoped.map(\.date).min()
        let target = crop.estimatedHarvestDate

        let progress: Double? = {
            guard let firstRecord, let target, target > firstRecord else { return nil }
            let elapsed = asOf.timeIntervalSince(firstRecord)
            let total = target.timeIntervalSince(firstRecord)
            return min(1, max(0, elapsed / total))
        }()

        // Tree loss is an observation the owner confirmed, never a guess: only
        // records that say so in their unit are counted.
        let lost = Int(
            scoped
                .filter { $0.activityType == .observation && ($0.unit ?? "").contains("lost") }
                .compactMap(\.quantity)
                .reduce(0, +)
        )
        let replaced = Int(
            scoped
                .filter { $0.activityType == .buyInput && ($0.unit ?? "").lowercased() == "trees" }
                .compactMap(\.quantity)
                .reduce(0, +)
        )

        return MilestoneSummary(
            title: title(for: crop),
            targetDate: target,
            firstRecordDate: firstRecord,
            daysRemaining: target.map {
                calendar.dateComponents(
                    [.day],
                    from: calendar.startOfDay(for: asOf),
                    to: calendar.startOfDay(for: $0)
                ).day ?? 0
            },
            progress: progress,
            investedToDate: scoped.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) },
            treesPlanted: crop.treeCount,
            treesLost: lost,
            treesReplaced: replaced,
            latestRecordDate: scoped.map(\.date).max()
        )
    }

    /// The countdown in the owner's words: `2 yr 4 mo away`, `In 3 months`, `Overdue`.
    static func countdownLabel(
        _ summary: MilestoneSummary,
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> String {
        guard let target = summary.targetDate else { return "No estimate recorded" }
        if target <= asOf { return "Expected already — no first harvest recorded" }
        let parts = calendar.dateComponents([.year, .month], from: asOf, to: target)
        let years = parts.year ?? 0
        let months = parts.month ?? 0
        if years > 0 {
            return months > 0 ? "\(years) yr \(months) mo away" : "\(years) yr away"
        }
        if months > 0 { return "\(months) mo away" }
        return "Within the month"
    }

    private static func title(for crop: Crop) -> String {
        switch crop.currentStage {
        case .preparation, .growing:
            "Expected first harvest"
        default:
            "Next expected harvest"
        }
    }
}
