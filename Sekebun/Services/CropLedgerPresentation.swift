import Foundation

/*
 What a crop's month actually says.

 The crop screen used to compute its own economics inline, which is how a literal
 `60_000_000` fertilizer bill ended up inside a `View`. Everything the screen states
 about money now derives here, from confirmed records only, and anything that is an
 estimate rather than an observation carries the record it was estimated from.

 This is also the layer a promptable dashboard would read: a block asks for a
 `CropMonthLedger` or a `HarvestCadence`, it never re-derives its own numbers.
*/

// MARK: - Commitment

/// Money the farm owes but has not yet spent.
///
/// The rules engine can tell that a fertilizer round is due; it cannot know what that
/// round will cost, because no such record exists yet. So the amount is estimated from
/// the last comparable round and is always presented as an estimate with its basis. A
/// commitment with no basis has no amount — "due, amount not recorded" is the honest
/// reading, and it is the one the screen shows.
struct CropCommitment: Equatable, Sendable {
    let label: String
    let symbolName: String
    /// Nil when no comparable round has ever been recorded.
    let amount: Int?
    /// The confirmed record the estimate came from.
    let basisDate: Date?

    var isEstimated: Bool { amount != nil }
}

// MARK: - Month ledger

/// One month of a crop, with recorded money and committed money kept apart.
///
/// Blending the two is what made the old screen's deltas meaningless: it compared a
/// month carrying a commitment against a month that carried none and reported the
/// difference as a decline in performance.
struct CropMonthLedger: Equatable, Sendable {
    let month: Date
    let harvestedKilograms: Double
    let revenue: Int
    let recordedCosts: Int
    /// Only ever set on the current month — a commitment is due now or not at all.
    let commitment: CropCommitment?

    /// Money that has actually moved.
    var recordedNet: Int { revenue - recordedCosts }

    /// Money that has moved, less what is already owed.
    var net: Int { recordedNet - (commitment?.amount ?? 0) }

    var hasActivity: Bool { revenue != 0 || recordedCosts != 0 || harvestedKilograms > 0 }

    /// Recorded cost per kilogram harvested. Nil when nothing was harvested.
    var costPerKilogram: Int? {
        guard harvestedKilograms > 0 else { return nil }
        return Int((Double(recordedCosts) / harvestedKilograms).rounded())
    }

    /// Realised price per kilogram harvested. Nil when nothing was harvested.
    var pricePerKilogram: Int? {
        guard harvestedKilograms > 0 else { return nil }
        return Int((Double(revenue) / harvestedKilograms).rounded())
    }

    /// The share of what the month earned that the outstanding commitment takes.
    var commitmentShare: Double? {
        guard let amount = commitment?.amount, amount > 0, recordedNet > 0 else { return nil }
        return min(1, Double(amount) / Double(recordedNet))
    }
}

// MARK: - Verdict

/// The sentence a crop's month opens with.
///
/// The screen's job is to answer "is this paying?" before it shows a single chart, so
/// the answer is written in words and the figure supports it — not the other way round.
struct CropVerdict: Equatable, Sendable {
    let headline: String
    let detail: String?
    /// True when the month loses money or has spent without selling. Drives the one
    /// place `signal` is allowed on this screen.
    let isAtRisk: Bool
}

// MARK: - Harvest cadence

/// One recorded harvest round.
struct HarvestRound: Identifiable, Equatable, Sendable {
    var id: Date { date }
    let date: Date
    let kilograms: Double
    /// Days since the previous recorded round. Nil for the earliest round shown.
    let gapDays: Int?
}

/// Palm's real rhythm: rounds, not months.
///
/// Every value here comes from confirmed harvest records. The previous strip divided
/// the calendar year into twenty-six equal blocks and lit one by day-of-year, which
/// looks like measurement and is arithmetic.
struct HarvestCadence: Equatable, Sendable {
    /// Oldest to newest.
    let rounds: [HarvestRound]
    /// Median gap between recorded rounds. Nil until two rounds exist.
    let typicalGapDays: Int?
    let daysSinceLastRound: Int?

    var heaviestRound: HarvestRound? { rounds.max { $0.kilograms < $1.kilograms } }

    /// A round is late when it has been meaningfully longer than the usual gap.
    /// Half again as long is the threshold; anything tighter reports noise as news.
    var isOverdue: Bool {
        guard let typicalGapDays, let daysSinceLastRound, typicalGapDays > 0 else { return false }
        return Double(daysSinceLastRound) > Double(typicalGapDays) * 1.5
    }
}

// MARK: - Derivation

@MainActor
enum CropLedgerPresentation {

    /// Twelve months of a crop, with the commitment attached to the current month only.
    static func monthLedgers(
        crop: Crop,
        activities: [Activity],
        attention: [AttentionItem],
        asOf: Date,
        monthCount: Int = 12
    ) -> [CropMonthLedger] {
        let points = FarmAnalytics.monthlyPerformance(
            for: crop.id,
            activities: activities,
            through: asOf,
            monthCount: monthCount
        )
        let commitment = self.commitment(
            crop: crop,
            activities: activities,
            attention: attention
        )
        return points.enumerated().map { index, point in
            CropMonthLedger(
                month: point.month,
                harvestedKilograms: point.harvestedKilograms,
                revenue: point.revenue,
                recordedCosts: point.costs,
                commitment: index == points.count - 1 ? commitment : nil
            )
        }
    }

    /// The outstanding operational commitment for a crop, priced from history.
    ///
    /// The rules engine flags that a round is due. The amount is the last comparable
    /// round's confirmed cost — an estimate, carried with the date it came from so the
    /// screen can say so rather than presenting it as a bill.
    static func commitment(
        crop: Crop,
        activities: [Activity],
        attention: [AttentionItem]
    ) -> CropCommitment? {
        let cropAttention = attention.filter { $0.cropID == crop.id }

        if cropAttention.contains(where: { $0.reason == .fertilizerDue }) {
            let basis = lastRound(of: .fertilize, for: crop, in: activities)
            return CropCommitment(
                label: "Fertilizer round due",
                symbolName: ActivityType.fertilize.symbolName,
                amount: basis?.amount,
                basisDate: basis?.date
            )
        }

        if cropAttention.contains(where: { $0.reason == .pruningDue }) {
            let basis = lastRound(of: .trim, for: crop, in: activities)
            return CropCommitment(
                label: "Pruning round due",
                symbolName: ActivityType.trim.symbolName,
                amount: basis?.amount,
                basisDate: basis?.date
            )
        }

        return nil
    }

    /// The sentence the screen opens on, given everything that needs the owner.
    ///
    /// A dashboard is an instrument panel, not a report: if something is outstanding,
    /// *that* is what the lead line says, and the month's money verdict moves down to
    /// be the evidence beneath it. With nothing outstanding, the money verdict leads
    /// as it always has.
    ///
    /// Only warnings and worse can take the lead. An info item is worth a row in the
    /// attention list, not the top of the screen.
    static func leadVerdict(
        for ledger: CropMonthLedger,
        subject: String,
        asOf: Date,
        actions: [AttentionAction]
    ) -> CropVerdict {
        let money = verdict(for: ledger, subject: subject, asOf: asOf)
        guard let lead = actions.first(where: { $0.severity >= .warning }) else { return money }
        return CropVerdict(
            headline: lead.title,
            detail: [lead.context, money.headline].joined(separator: " · "),
            isAtRisk: lead.isUrgent || money.isAtRisk
        )
    }

    /// Plain language first. The figure beneath it is the evidence for the sentence.
    static func verdict(
        for ledger: CropMonthLedger,
        subject: String,
        asOf: Date
    ) -> CropVerdict {
        let month = SekebunFormatters.monthName.string(from: ledger.month)

        guard ledger.hasActivity else {
            return CropVerdict(
                headline: "Nothing recorded for \(month) yet.",
                detail: "Capture a field update to see how the month is going.",
                isAtRisk: false
            )
        }

        if ledger.revenue == 0 {
            return CropVerdict(
                headline: "\(month) is all spend so far.",
                detail: "No sale has been recorded against \(subject) this month.",
                isAtRisk: true
            )
        }

        if ledger.net <= 0 {
            let gap = SekebunFormatters.money(abs(ledger.net))
            let pricedCommitment = ledger.commitment.flatMap { $0.amount == nil ? nil : $0 }
            return CropVerdict(
                headline: "\(month) does not cover its costs.",
                detail: pricedCommitment.map { "\(gap) short once the \($0.label.lowercased()) is paid." }
                    ?? "Costs run \(gap) ahead of what was sold.",
                isAtRisk: true
            )
        }

        if let share = ledger.commitmentShare, share >= 0.35, let commitment = ledger.commitment {
            let percent = share.formatted(.percent.precision(.fractionLength(0)))
            return CropVerdict(
                headline: "\(month) is paying.",
                detail: "The \(commitment.label.lowercased()) takes \(percent) of it.",
                isAtRisk: false
            )
        }

        return CropVerdict(
            headline: "\(month) is paying.",
            detail: nil,
            isAtRisk: false
        )
    }

    /// Palm's harvest rounds, newest last, from confirmed harvest records only.
    static func harvestCadence(
        crop: Crop,
        activities: [Activity],
        asOf: Date,
        roundLimit: Int = 12
    ) -> HarvestCadence {
        let calendar = FarmAnalytics.localCalendar
        let harvests = activities
            .filter { $0.cropID == crop.id && $0.activityType == .harvest && $0.date <= asOf }
            .filter { FarmAnalytics.harvestedKilograms(for: $0) > 0 }
            .sorted { $0.date < $1.date }
            .suffix(roundLimit)

        var rounds: [HarvestRound] = []
        var previousDate: Date?
        for harvest in harvests {
            rounds.append(
                HarvestRound(
                    date: harvest.date,
                    kilograms: FarmAnalytics.harvestedKilograms(for: harvest),
                    gapDays: previousDate.map { days(from: $0, to: harvest.date, calendar: calendar) }
                )
            )
            previousDate = harvest.date
        }

        let gaps = rounds.compactMap(\.gapDays).filter { $0 > 0 }.sorted()
        return HarvestCadence(
            rounds: rounds,
            typicalGapDays: gaps.isEmpty ? nil : gaps[gaps.count / 2],
            daysSinceLastRound: rounds.last.map { days(from: $0.date, to: asOf, calendar: calendar) }
        )
    }

    // MARK: - Support

    private static func lastRound(
        of type: ActivityType,
        for crop: Crop,
        in activities: [Activity]
    ) -> (amount: Int, date: Date)? {
        let candidate = activities
            .filter { $0.cropID == crop.id && $0.activityType == type }
            .filter { FarmAnalytics.costValue(for: $0) > 0 }
            .max { $0.date < $1.date }
        guard let candidate else { return nil }
        return (FarmAnalytics.costValue(for: candidate), candidate.date)
    }

    private static func days(from earlier: Date, to later: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: earlier),
            to: calendar.startOfDay(for: later)
        ).day ?? 0
    }
}

// MARK: - Season

/// The regional wet season, as a set of calendar months.
///
/// This is an agronomic constant for the farm's region, **not** a recorded observation
/// — no rainfall evidence exists in the ledger — so the chart labels it as regional
/// rather than implying it was measured here. Expressed as month numbers so the band
/// moves with the calendar instead of being pinned to fixture dates.
enum SawitSeason {
    static let rainyMonths: Set<Int> = [9, 10, 11, 12]

    /// Contiguous rainy spans covering the given months, for shading a chart.
    static func rainySpans(across months: [Date], calendar: Calendar) -> [DateInterval] {
        var spans: [DateInterval] = []
        var openStart: Date?
        var lastEnd: Date?

        for month in months {
            let end = calendar.date(byAdding: .month, value: 1, to: month) ?? month
            if rainyMonths.contains(calendar.component(.month, from: month)) {
                if openStart == nil { openStart = month }
                lastEnd = end
            } else if let start = openStart, let close = lastEnd {
                spans.append(DateInterval(start: start, end: close))
                openStart = nil
                lastEnd = nil
            }
        }
        if let start = openStart, let close = lastEnd {
            spans.append(DateInterval(start: start, end: close))
        }
        return spans
    }
}
