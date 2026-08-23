import Foundation

/// Everything the goal-aware rules read, as plain values.
///
/// Taking a value snapshot rather than the SwiftData models keeps every rule a pure
/// function that can be unit-tested without a store — the same property the existing
/// rules have, and the reason they can be trusted to argue toward an action.
struct GoalAwareInput: Sendable {
    var cropID: UUID
    var cropName: String
    var cropType: CropType
    var stage: CropStage
    var goal: String
    var activities: [Activity]
    var blocks: [Block]
    var program: Program?
    var placedModules: Set<String>
    var openGapCount: Int
    var specCreatedAt: Date?
}

/// Rules a dashboard's goal registers.
///
/// A dashboard that only displays is a report. These are what make it an instrument
/// panel: each rule turns a pattern in the confirmed ledger into one decision the
/// owner can act on, and the verdict module composes its lead sentence from the
/// highest-severity item among them.
@MainActor
enum GoalAwareRules {

    /// Program actuals may fall this far behind the period's plan before the pace
    /// rule speaks. Below it, normal variation would cry wolf every fortnight.
    static let paceTolerance = 0.15
    /// A producing block is late once it has gone this much longer than its own
    /// typical gap without a harvest.
    static let rotationTolerance = 1.5
    static let treatmentFollowUpDays = 14
    static let costAnomalyMultiplier = 2.0
    static let costAnomalyMinimumSample = 3
    static let baselineMissingDays = 7

    static func items(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> [AttentionItem] {
        var output: [AttentionItem] = []
        output.append(contentsOf: programPace(input, asOf: asOf, calendar: calendar))
        output.append(contentsOf: rotationGap(input, asOf: asOf, calendar: calendar))
        output.append(contentsOf: treatmentFollowUp(input, asOf: asOf, calendar: calendar))
        output.append(contentsOf: costAnomaly(input, asOf: asOf, calendar: calendar))
        output.append(contentsOf: observationSpike(input, asOf: asOf, calendar: calendar))
        output.append(contentsOf: baselineMissing(input, asOf: asOf, calendar: calendar))
        output.append(contentsOf: stageTransition(input, asOf: asOf))
        return output
    }

    // MARK: - Program pace

    /// Speaks at a period boundary, not continuously: a plan that is behind in
    /// month two of a twelve-month period is not yet news.
    static func programPace(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar
    ) -> [AttentionItem] {
        guard let program = input.program else { return [] }
        let progress = ProgramPresentation.progress(
            program: program,
            blocks: input.blocks,
            activities: input.activities,
            asOf: asOf,
            calendar: calendar
        )
        guard let closed = progress.periods.last(where: { $0.isComplete }) else { return [] }
        guard closed.target > 0 else { return [] }
        let shortfallFraction = closed.shortfall / closed.target
        guard shortfallFraction > paceTolerance else { return [] }

        let done = closed.actual.formatted(.number.precision(.fractionLength(0...1)))
        let planned = closed.target.formatted(.number.precision(.fractionLength(0...1)))
        return [
            AttentionItem(
                id: "program-pace-\(program.id.uuidString)-\(closed.id)",
                cropID: input.cropID,
                cropName: input.cropName,
                reason: .programPace,
                severity: .warning,
                title: "\(program.name) is behind plan",
                detail: "\(done) of \(planned) ha \(closed.metric.displayName.lowercased()) in the period that just closed.",
                evidenceDate: progress.latestRecordDate
            )
        ]
    }

    // MARK: - Rotation gap

    /// A producing block that has gone far past its own cadence. Measured per block
    /// against that block's history, so a slow zone is not judged by a fast one.
    static func rotationGap(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar
    ) -> [AttentionItem] {
        guard !input.blocks.isEmpty else { return [] }
        var output: [AttentionItem] = []

        for block in input.blocks {
            let harvests = input.activities
                .filter { $0.blockID == block.id && $0.activityType == .harvest && $0.date <= asOf }
                .sorted { $0.date < $1.date }
            guard harvests.count >= 3, let last = harvests.last else { continue }

            let gaps = zip(harvests, harvests.dropFirst()).map {
                days(from: $0.date, to: $1.date, calendar: calendar)
            }.filter { $0 > 0 }.sorted()
            guard !gaps.isEmpty else { continue }
            let typical = gaps[gaps.count / 2]
            let since = days(from: last.date, to: asOf, calendar: calendar)
            guard Double(since) > Double(typical) * rotationTolerance else { continue }

            output.append(
                AttentionItem(
                    id: "rotation-gap-\(block.id.uuidString)",
                    cropID: input.cropID,
                    cropName: input.cropName,
                    reason: .rotationGap,
                    severity: .warning,
                    title: "Block \(block.label) is overdue for a round",
                    detail: "\(since) days since the last harvest; this block's usual gap is \(typical).",
                    evidenceDate: last.date
                )
            )
        }
        return output
    }

    // MARK: - Treatment follow-up

    /// A treatment was bought because of an observation. Nobody has looked again.
    /// Info at first, a warning once it is twice overdue.
    static func treatmentFollowUp(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar
    ) -> [AttentionItem] {
        let watch = ObservationPresentation.pestWatch(
            activities: input.activities,
            blocks: input.blocks,
            asOf: asOf,
            calendar: calendar
        )
        return watch.open.compactMap { item -> AttentionItem? in
            guard item.hasTreatment, item.daysSince >= treatmentFollowUpDays else { return nil }
            let isOverdue = item.daysSince >= treatmentFollowUpDays * 2
            return AttentionItem(
                id: "treatment-follow-up-\(item.observationID.uuidString)",
                cropID: input.cropID,
                cropName: input.cropName,
                reason: .treatmentFollowUp,
                severity: isOverdue ? .warning : .info,
                title: "Check the treated \(item.category.displayName.lowercased()) again",
                detail: "Treated \(item.daysSince) days ago with no follow-up observation since.",
                evidenceDate: item.date
            )
        }
    }

    // MARK: - Cost anomaly

    /// A category that cost far more this month than it usually does. Needs a real
    /// history first — a mean over two months is not a norm.
    static func costAnomaly(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar
    ) -> [AttentionItem] {
        guard let thisMonth = calendar.date(
            from: calendar.dateComponents([.year, .month], from: asOf)
        ) else { return [] }

        let trailingMonths: [Date] = (1...6).compactMap {
            calendar.date(byAdding: .month, value: -$0, to: thisMonth)
        }
        var output: [AttentionItem] = []

        for category in CostCategory.allCases {
            let current = spend(
                input.activities, category: category, month: thisMonth, calendar: calendar, asOf: asOf
            )
            guard current > 0 else { continue }
            let history = trailingMonths.map {
                spend(input.activities, category: category, month: $0, calendar: calendar, asOf: asOf)
            }
            let sample = history.filter { $0 > 0 }
            guard sample.count >= costAnomalyMinimumSample else { continue }
            let mean = Double(sample.reduce(0, +)) / Double(sample.count)
            guard mean > 0, Double(current) > mean * costAnomalyMultiplier else { continue }

            output.append(
                AttentionItem(
                    id: "cost-anomaly-\(category.rawValue)-\(calendar.component(.month, from: thisMonth))",
                    cropID: input.cropID,
                    cropName: input.cropName,
                    reason: .costAnomaly,
                    severity: .info,
                    title: "\(category.displayName) spend is unusually high",
                    detail: SekebunFormatters.money(current)
                        + " this month against a \(sample.count)-month average of "
                        + SekebunFormatters.money(Int(mean.rounded())) + ".",
                    evidenceDate: latestDate(
                        input.activities, category: category, month: thisMonth, calendar: calendar
                    )
                )
            )
        }
        return output
    }

    // MARK: - Observation spike

    /// More of one kind of trouble this month than the same month usually brings.
    /// Compared against the crop's own seasonality, not an absolute count.
    static func observationSpike(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar
    ) -> [AttentionItem] {
        let month = calendar.component(.month, from: asOf)
        let year = calendar.component(.year, from: asOf)
        let observations = input.activities.filter {
            $0.activityType == .observation && $0.date <= asOf && $0.observationCategory != nil
        }
        var output: [AttentionItem] = []

        for category in ObservationCategory.allCases {
            let thisMonth = observations.filter {
                $0.observationCategory == category
                    && calendar.component(.month, from: $0.date) == month
                    && calendar.component(.year, from: $0.date) == year
            }
            guard thisMonth.count >= 2 else { continue }

            let priorYears = observations.filter {
                $0.observationCategory == category
                    && calendar.component(.month, from: $0.date) == month
                    && calendar.component(.year, from: $0.date) != year
            }
            let yearsSeen = Set(priorYears.map { calendar.component(.year, from: $0.date) }).count
            guard yearsSeen >= 1 else { continue }
            let norm = Double(priorYears.count) / Double(yearsSeen)
            guard Double(thisMonth.count) > max(norm, 1) else { continue }

            let monthName = SekebunFormatters.monthName.string(from: asOf)
            output.append(
                AttentionItem(
                    id: "observation-spike-\(category.rawValue)-\(year)-\(month)",
                    cropID: input.cropID,
                    cropName: input.cropName,
                    reason: .observationSpike,
                    severity: .info,
                    title: "More \(category.displayName.lowercased()) reports than usual",
                    detail: "\(thisMonth.count) this \(monthName) against a usual "
                        + norm.formatted(.number.precision(.fractionLength(0...1))) + ".",
                    evidenceDate: thisMonth.map(\.date).max()
                )
            )
        }
        return output
    }

    // MARK: - Baseline missing

    /// A module has been rendering on nothing for over a week. Either the fact is
    /// missing or the module does not belong on this screen — and both are the
    /// owner's call, so the item offers to open the tune sheet.
    static func baselineMissing(
        _ input: GoalAwareInput,
        asOf: Date,
        calendar: Calendar
    ) -> [AttentionItem] {
        guard input.placedModules.contains(ModuleID.blockBoard.rawValue) else { return [] }
        guard let created = input.specCreatedAt,
              days(from: created, to: asOf, calendar: calendar) > baselineMissingDays
        else { return [] }

        let board = BlockBoardPresentation.summary(
            blocks: input.blocks,
            activities: input.activities,
            asOf: asOf,
            calendar: calendar
        )
        guard !board.blocksAwaitingBaseline.isEmpty else { return [] }

        let labels = board.blocksAwaitingBaseline
        let named = labels.count <= 3
            ? labels.joined(separator: ", ")
            : "\(labels.prefix(3).joined(separator: ", ")) and \(labels.count - 3) more"
        return [
            AttentionItem(
                id: "baseline-missing-\(input.cropID.uuidString)",
                cropID: input.cropID,
                cropName: input.cropName,
                reason: .baselineMissing,
                severity: .info,
                title: "The block board is still empty",
                detail: "No land recorded yet for Block \(named). Say how much is cleared, or take the board off this screen.",
                evidenceDate: board.cells.compactMap(\.latestRecordDate).max()
            )
        ]
    }

    // MARK: - Stage transition

    /// The records imply the screen should change shape. **Never auto-swap** — this
    /// is an offer, and the owner confirms it in the tune sheet like any proposal.
    static func stageTransition(_ input: GoalAwareInput, asOf: Date) -> [AttentionItem] {
        // First income on a crop whose screen has no money instrument on it.
        let hasIncome = input.activities.contains {
            $0.activityType == .sell && $0.date <= asOf && FarmAnalytics.revenueValue(for: $0) > 0
        }
        if hasIncome, !input.placedModules.contains(ModuleID.moneyInstrument.rawValue) {
            return [
                AttentionItem(
                    id: "stage-transition-income-\(input.cropID.uuidString)",
                    cropID: input.cropID,
                    cropName: input.cropName,
                    reason: .stageTransition,
                    severity: .info,
                    title: "First \(input.cropName.lowercased()) income recorded",
                    detail: "Want this dashboard to start tracking whether the crop pays?",
                    evidenceDate: input.activities
                        .filter { $0.activityType == .sell }.map(\.date).max()
                )
            ]
        }

        // A program that has reached its plan.
        if let program = input.program,
           input.placedModules.contains(ModuleID.programProgress.rawValue) {
            let progress = ProgramPresentation.progress(
                program: program,
                blocks: input.blocks,
                activities: input.activities,
                asOf: asOf
            )
            if progress.totalTarget > 0, progress.cumulativeActual >= progress.totalTarget {
                return [
                    AttentionItem(
                        id: "stage-transition-program-\(program.id.uuidString)",
                        cropID: input.cropID,
                        cropName: input.cropName,
                        reason: .stageTransition,
                        severity: .info,
                        title: "\(program.name) is complete",
                        detail: "Want this dashboard to move on to a harvest view?",
                        evidenceDate: progress.latestRecordDate
                    )
                ]
            }
        }

        return []
    }

    // MARK: - Support

    private static func spend(
        _ activities: [Activity],
        category: CostCategory,
        month: Date,
        calendar: Calendar,
        asOf: Date
    ) -> Int {
        activities
            .filter { $0.date <= asOf && $0.costCategory == category }
            .filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
    }

    private static func latestDate(
        _ activities: [Activity],
        category: CostCategory,
        month: Date,
        calendar: Calendar
    ) -> Date? {
        activities
            .filter { $0.costCategory == category }
            .filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .map(\.date).max()
    }

    private static func days(from earlier: Date, to later: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: earlier),
            to: calendar.startOfDay(for: later)
        ).day ?? 0
    }
}
