import Foundation

/// The Inbox is the farm's input. Once evidence is decided it becomes a record, and
/// records are filed by kind so the owner can answer "what did inputs cost this
/// month?" from the same screen that received them.
///
/// The grouping is deliberately coarse — six folders an owner already thinks in,
/// not one per `ActivityType`.
enum LedgerFolder: String, CaseIterable, Identifiable, Sendable {
    case sales
    case harvests
    case costs
    case observations
    case transfers
    case filed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sales: "Sales"
        case .harvests: "Harvests"
        case .costs: "Costs"
        case .observations: "Field notes"
        case .transfers: "Transfers"
        case .filed: "Filed"
        }
    }

    var symbolName: String {
        switch self {
        case .sales: "banknote"
        case .harvests: "basket"
        case .costs: "cart"
        case .observations: "eye"
        case .transfers: "arrow.left.arrow.right"
        case .filed: "archivebox"
        }
    }

    /// Which confirmed records belong in this folder. `filed` holds evidence the
    /// owner kept without creating a record, so it has no activity types.
    var activityTypes: Set<ActivityType> {
        switch self {
        case .sales: [.sell]
        case .harvests: [.harvest]
        case .costs: [.buyInput, .fertilize, .spray, .trim, .clearLand, .plant]
        case .observations: [.observation]
        case .transfers: [.transferMoney]
        case .filed: []
        }
    }

    /// How the folder's rollup should read.
    enum Measure {
        case money
        case weight
        case countOnly
    }

    var measure: Measure {
        switch self {
        case .sales, .costs, .transfers: .money
        case .harvests: .weight
        case .observations, .filed: .countOnly
        }
    }
}

/// One folder's summary for a period.
struct LedgerFolderSummary: Identifiable, Equatable {
    let folder: LedgerFolder
    let count: Int
    let detail: String

    var id: String { folder.rawValue }
    var isEmpty: Bool { count == 0 }
}

enum LedgerFolderPresentation {

    /// The month the ledger should summarise: the most recent one that actually has
    /// records. Summarising an empty current month reports nothing happened when the
    /// truth is simply that the month is young.
    static func summaryMonth(
        activities: [Activity],
        asOf: Date,
        calendar: Calendar
    ) -> Date {
        let months = activities
            .filter { $0.date <= asOf }
            .compactMap { calendar.date(from: calendar.dateComponents([.year, .month], from: $0.date)) }
        let fallback = calendar.date(from: calendar.dateComponents([.year, .month], from: asOf)) ?? asOf
        return months.max() ?? fallback
    }

    static func activities(
        in folder: LedgerFolder,
        from activities: [Activity]
    ) -> [Activity] {
        guard !folder.activityTypes.isEmpty else { return [] }
        return activities.filter { folder.activityTypes.contains($0.activityType) }
    }

    static func summaries(
        activities: [Activity],
        filedDrafts: [ExtractionDraft],
        month: Date,
        calendar: Calendar
    ) -> [LedgerFolderSummary] {
        let monthActivities = activities.filter {
            calendar.isDate($0.date, equalTo: month, toGranularity: .month)
        }

        return LedgerFolder.allCases.map { folder in
            guard folder != .filed else {
                return LedgerFolderSummary(
                    folder: .filed,
                    count: filedDrafts.count,
                    detail: filedDrafts.isEmpty ? "nothing filed" : "kept as evidence"
                )
            }

            let matches = self.activities(in: folder, from: monthActivities)
            return LedgerFolderSummary(
                folder: folder,
                count: matches.count,
                detail: detail(for: folder, activities: matches)
            )
        }
    }

    private static func detail(for folder: LedgerFolder, activities: [Activity]) -> String {
        guard !activities.isEmpty else { return "none this month" }
        switch folder.measure {
        case .money:
            let total = activities.reduce(0) { $0 + ($1.totalValue ?? 0) }
            return SekebunFormatters.money(total)
        case .weight:
            let kilograms = activities.reduce(0.0) { partial, activity in
                guard activity.unit?.lowercased() == "kg" else { return partial }
                return partial + (activity.quantity ?? 0)
            }
            return SekebunFormatters.weight(kilograms: kilograms)
        case .countOnly:
            let crops = Set(activities.compactMap(\.cropID)).count
            return crops <= 1 ? "1 crop" : "\(crops) crops"
        }
    }
}
