import Foundation

/// One period of a program: what was planned, what the records say happened.
struct ProgramPeriodProgress: Identifiable, Equatable, Sendable {
    let periodStart: Date
    let periodEnd: Date
    let metric: ProgramTarget.Metric
    let target: Double
    /// Derived from the same `LandState` fold the block board reads, so the program
    /// and the board can never disagree.
    let actual: Double
    let isComplete: Bool

    var id: String { "\(periodStart.timeIntervalSince1970)-\(metric.rawValue)" }
    var fraction: Double { target > 0 ? min(1.5, actual / target) : 0 }
    var shortfall: Double { max(0, target - actual) }
}

struct ProgramProgress: Equatable, Sendable {
    let programID: UUID
    let name: String
    let periods: [ProgramPeriodProgress]
    let metric: ProgramTarget.Metric
    /// What the plan says should be done by now — zero before the first period ends.
    let cumulativeTarget: Double
    /// What the whole program adds up to, so a plan that has not reached its first
    /// milestone still reads as "0 of 50 ha" rather than the meaningless "0 of 0".
    let totalTarget: Double
    let cumulativeActual: Double
    /// Positive means ahead of plan, in months. `nil` when there is not enough of a
    /// plan to compare against.
    let paceMonths: Int?
    let latestRecordDate: Date?

    var isEmpty: Bool { periods.isEmpty }

    /// "3 mo ahead", "1 mo behind", "on plan".
    var paceLabel: String {
        guard let paceMonths else { return "Not enough plan to compare" }
        if paceMonths == 0 { return "On plan" }
        return paceMonths > 0 ? "\(paceMonths) mo ahead" : "\(-paceMonths) mo behind"
    }

    var isBehind: Bool { (paceMonths ?? 0) < 0 }
}

/// One period of the bridge: what the producing blocks brought in against what the
/// program spent. "The old trees fund the clearing", as an arithmetic fact.
struct CashflowBridgePeriod: Identifiable, Equatable, Sendable {
    let periodStart: Date
    let periodEnd: Date
    let income: Int
    let programSpend: Int

    var id: Date { periodStart }
    var net: Int { income - programSpend }
    var isFunded: Bool { income >= programSpend }
}

struct CashflowBridge: Equatable, Sendable {
    let periods: [CashflowBridgePeriod]
    let totalIncome: Int
    let totalProgramSpend: Int
    let latestRecordDate: Date?

    var isEmpty: Bool { totalIncome == 0 && totalProgramSpend == 0 }
    var coverage: Double? {
        guard totalProgramSpend > 0 else { return nil }
        return Double(totalIncome) / Double(totalProgramSpend)
    }
}

@MainActor
enum ProgramPresentation {

    // MARK: - Progress

    static func progress(
        program: Program,
        blocks: [Block],
        activities: [Activity],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> ProgramProgress {
        let targets = program.targets.sorted { $0.periodStart < $1.periodStart }
        let metric = targets.first?.resolvedMetric ?? .replantedHa

        let periods = targets.compactMap { target -> ProgramPeriodProgress? in
            guard let resolved = target.resolvedMetric else { return nil }
            let scope = blocks.filter { block in
                guard let focus = target.blockIDs else { return true }
                return focus.contains(block.id)
            }
            let atEnd = value(
                of: resolved,
                blocks: scope,
                activities: activities,
                asOf: min(target.periodEnd, asOf)
            )
            let atStart = value(
                of: resolved,
                blocks: scope,
                activities: activities,
                asOf: min(target.periodStart, asOf)
            )
            return ProgramPeriodProgress(
                periodStart: target.periodStart,
                periodEnd: target.periodEnd,
                metric: resolved,
                target: target.target,
                actual: max(0, atEnd - atStart),
                isComplete: target.periodEnd <= asOf
            )
        }

        let cumulativeTarget = periods
            .filter { $0.periodEnd <= asOf }
            .reduce(0) { $0 + $1.target }
        let cumulativeActual = value(
            of: metric,
            blocks: blocks,
            activities: activities,
            asOf: asOf
        )

        return ProgramProgress(
            programID: program.id,
            name: program.name,
            periods: periods,
            metric: metric,
            cumulativeTarget: cumulativeTarget,
            totalTarget: periods.reduce(0) { $0 + $1.target },
            cumulativeActual: cumulativeActual,
            paceMonths: pace(
                periods: periods,
                cumulativeActual: cumulativeActual,
                asOf: asOf,
                calendar: calendar
            ),
            latestRecordDate: activities
                .filter { $0.activityType.measuresLandArea && $0.date <= asOf }
                .map(\.date).max()
        )
    }

    /// Pace in whole months: find the period whose cumulative plan the actuals have
    /// already reached, and compare that period's end with today. A plan that has
    /// not started, or actuals with nothing to compare against, reports nothing.
    private static func pace(
        periods: [ProgramPeriodProgress],
        cumulativeActual: Double,
        asOf: Date,
        calendar: Calendar
    ) -> Int? {
        guard !periods.isEmpty else { return nil }
        var running = 0.0
        var reachedEnd: Date?
        for period in periods {
            running += period.target
            if cumulativeActual >= running {
                reachedEnd = period.periodEnd
            }
        }
        guard let reachedEnd else {
            // Behind even the first period: measure against the period we are in.
            guard let current = periods.first(where: { $0.periodStart <= asOf && asOf <= $0.periodEnd })
                ?? periods.first
            else { return nil }
            guard current.periodStart <= asOf else { return nil }
            let months = calendar.dateComponents(
                [.month],
                from: current.periodStart,
                to: asOf
            ).month ?? 0
            return months == 0 ? 0 : -months
        }
        let months = calendar.dateComponents(
            [.month],
            from: asOf,
            to: reachedEnd
        ).month ?? 0
        return months
    }

    private static func value(
        of metric: ProgramTarget.Metric,
        blocks: [Block],
        activities: [Activity],
        asOf: Date
    ) -> Double {
        let state = LandStateReducer.across(blocks: blocks, activities: activities, asOf: asOf)
        switch metric {
        case .clearedHa: return state.clearedHa
        case .replantedHa: return state.replantedHa
        }
    }

    // MARK: - Cashflow bridge

    /// Income is confirmed sales on this crop. Program spend is the money recorded
    /// against the land work the program is about — clearing and planting — so the
    /// bridge compares the two things the owner actually said fund each other.
    static func cashflowBridge(
        program: Program,
        activities: [Activity],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> CashflowBridge {
        let targets = program.targets.sorted { $0.periodStart < $1.periodStart }
        let windows: [(start: Date, end: Date)] = targets.isEmpty
            ? [(program.startDate, program.endDate)]
            : targets.map { ($0.periodStart, $0.periodEnd) }

        let periods = windows.map { window -> CashflowBridgePeriod in
            let inWindow = activities.filter {
                $0.date >= window.start && $0.date < window.end && $0.date <= asOf
            }
            return CashflowBridgePeriod(
                periodStart: window.start,
                periodEnd: window.end,
                income: inWindow.reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) },
                programSpend: inWindow
                    .filter { $0.activityType.measuresLandArea }
                    .reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
            )
        }

        return CashflowBridge(
            periods: periods,
            totalIncome: periods.reduce(0) { $0 + $1.income },
            totalProgramSpend: periods.reduce(0) { $0 + $1.programSpend },
            latestRecordDate: activities.filter { $0.date <= asOf }.map(\.date).max()
        )
    }

    /// The active program for a crop, if it has one. Never guesses between two.
    static func activeProgram(for crop: Crop, asOf: Date) -> Program? {
        let candidates = crop.programs.filter { !$0.isArchived }
        if candidates.count == 1 { return candidates.first }
        return candidates
            .filter { $0.startDate <= asOf && asOf <= $0.endDate }
            .max { $0.createdAt < $1.createdAt }
    }
}
