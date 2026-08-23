import Foundation

/// How much of a block is cleared, replanted, or still untouched.
///
/// This is a **fold over confirmed activities**, never a stored status flag. A
/// block cannot be "marked cleared"; it becomes cleared because `clearLand`
/// records say so, and every hectare on this screen leads back to the record —
/// and then the evidence — that put it there.
///
/// The three segments partition the block:
///
///     replanted + clearedAwaitingHa + untouchedHa == areaHa
///
/// `clearedHa` is the *total* cleared area, which includes whatever has since
/// been replanted, because that is how an owner says it: "30% cleared, and 10%
/// of that replanted".
struct LandState: Equatable, Sendable {
    let areaHa: Double
    let clearedHa: Double
    let replantedHa: Double
    /// True when the records add up to more land than the block has. The value is
    /// clamped rather than hidden, and the discrepancy is reported so the owner
    /// can correct the record instead of the number quietly lying.
    let isOverReported: Bool
    /// The newest supporting record, for the freshness stamp every module owes.
    let latestRecordDate: Date?
    let recordCount: Int

    var untouchedHa: Double { max(0, areaHa - clearedHa) }
    var clearedAwaitingHa: Double { max(0, clearedHa - replantedHa) }

    var clearedFraction: Double { areaHa > 0 ? clearedHa / areaHa : 0 }
    var replantedFraction: Double { areaHa > 0 ? replantedHa / areaHa : 0 }

    var hasAnyRecord: Bool { recordCount > 0 }

    static func empty(areaHa: Double) -> LandState {
        LandState(
            areaHa: max(0, areaHa),
            clearedHa: 0,
            replantedHa: 0,
            isOverReported: false,
            latestRecordDate: nil,
            recordCount: 0
        )
    }
}

enum LandStateReducer {

    /// Land state for one block as of a date.
    ///
    /// Activities are folded in date order so the result is monotonic per event
    /// date: replaying the same records always lands on the same state, and a
    /// later `asOf` can never show less progress than an earlier one.
    static func of(
        block: Block,
        activities: [Activity],
        asOf: Date = Date()
    ) -> LandState {
        of(
            blockID: block.id,
            areaHa: block.areaHa,
            activities: activities,
            asOf: asOf
        )
    }

    static func of(
        blockID: UUID,
        areaHa: Double,
        activities: [Activity],
        asOf: Date = Date()
    ) -> LandState {
        let relevant = activities
            .filter { $0.blockID == blockID && $0.date <= asOf && $0.activityType.measuresLandArea }
            .sorted { $0.date < $1.date }

        return fold(areaHa: areaHa, records: relevant.map(LandRecord.init(activity:)))
    }

    /// Aggregate land state across several blocks — the crop-level roll-up the
    /// verdict line and program progress both read.
    static func across(
        blocks: [Block],
        activities: [Activity],
        asOf: Date = Date()
    ) -> LandState {
        let states = blocks.map { of(block: $0, activities: activities, asOf: asOf) }
        let dates = states.compactMap(\.latestRecordDate)
        return LandState(
            areaHa: states.reduce(0) { $0 + $1.areaHa },
            clearedHa: states.reduce(0) { $0 + $1.clearedHa },
            replantedHa: states.reduce(0) { $0 + $1.replantedHa },
            isOverReported: states.contains(where: \.isOverReported),
            latestRecordDate: dates.max(),
            recordCount: states.reduce(0) { $0 + $1.recordCount }
        )
    }

    // MARK: - Fold

    /// The value-typed core, so the arithmetic is testable without SwiftData.
    struct LandRecord: Equatable, Sendable {
        let type: ActivityType
        let hectares: Double
        let date: Date

        init(type: ActivityType, hectares: Double, date: Date) {
            self.type = type
            self.hectares = hectares
            self.date = date
        }

        init(activity: Activity) {
            self.type = activity.activityType
            self.hectares = LandStateReducer.hectares(for: activity)
            self.date = activity.date
        }
    }

    static func fold(areaHa: Double, records: [LandRecord]) -> LandState {
        let area = max(0, areaHa)
        let ordered = records
            .filter { $0.type.measuresLandArea && $0.hectares > 0 }
            .sorted { $0.date < $1.date }
        guard !ordered.isEmpty else { return .empty(areaHa: area) }

        var clearedRaw = 0.0
        var replantedRaw = 0.0
        for record in ordered {
            switch record.type {
            case .clearLand:
                clearedRaw += record.hectares
            case .plant:
                replantedRaw += record.hectares
            default:
                continue
            }
        }

        // Planting implies the land was cleared, even when no clearing record was
        // ever captured — a replanted hectare is not also an untouched one.
        let impliedCleared = max(clearedRaw, replantedRaw)
        let cleared = min(impliedCleared, area)
        let replanted = min(replantedRaw, cleared)
        let overReported = clearedRaw > area || replantedRaw > area

        return LandState(
            areaHa: area,
            clearedHa: cleared,
            replantedHa: replanted,
            isOverReported: overReported,
            latestRecordDate: ordered.last?.date,
            recordCount: ordered.count
        )
    }

    /// Land records carry their quantity in hectares. A record in another unit is
    /// not silently converted — unassigned beats wrong — except for the one
    /// conversion that is unambiguous.
    static func hectares(for activity: Activity) -> Double {
        guard activity.activityType.measuresLandArea, let quantity = activity.quantity else { return 0 }
        switch activity.unit?.lowercased() {
        case nil, "", "ha", "hectare", "hectares", "hektar", "hektare":
            return max(0, quantity)
        case "m2", "m²", "sqm":
            return max(0, quantity / 10_000)
        default:
            return 0
        }
    }
}
