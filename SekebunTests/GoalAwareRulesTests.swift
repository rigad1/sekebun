import SwiftData
import XCTest
@testable import Sekebun

/// CP-F invariants: goal-aware rules are pure functions over confirmed records, each
/// speaks only when it has enough evidence to be worth interrupting for, and a
/// stage-transition item is an offer to reshape the screen — never a swap.
@MainActor
final class GoalAwareRulesTests: XCTestCase {

    // MARK: - Program pace

    func testProgramPaceSpeaksOnlyAfterAPeriodHasClosed() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        let program = Program(
            crop: world.crop, name: "Replant 20 ha over 2 years", kind: "replant",
            startDate: date(2026, 1, 1), endDate: date(2028, 1, 1),
            targets: [
                ProgramTarget(periodStart: date(2026, 1, 1), periodEnd: date(2027, 1, 1), metric: "clearedHa", target: 10, blockIDs: nil),
                ProgramTarget(periodStart: date(2027, 1, 1), periodEnd: date(2028, 1, 1), metric: "clearedHa", target: 10, blockIDs: nil)
            ]
        )
        context.insert(program)
        try confirmLandRecord(world, block: world.blocks[0], hectares: 4, on: date(2026, 6, 1), in: context)

        // Mid-period: behind, but not yet news.
        XCTAssertTrue(
            GoalAwareRules.programPace(
                input(world, program: program), asOf: date(2026, 9, 1), calendar: calendar
            ).isEmpty
        )

        // The period has closed at 4 of 10 hectares.
        let afterClose = GoalAwareRules.programPace(
            input(world, program: program), asOf: date(2027, 2, 1), calendar: calendar
        )
        XCTAssertEqual(afterClose.count, 1)
        XCTAssertEqual(afterClose.first?.reason, .programPace)
        XCTAssertEqual(afterClose.first?.severity, .warning)
        XCTAssertTrue(afterClose.first?.detail.contains("4 of 10 ha") == true)
    }

    func testProgramPaceStaysQuietWithinTolerance() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        let program = Program(
            crop: world.crop, name: "Replant", kind: "replant",
            startDate: date(2026, 1, 1), endDate: date(2027, 1, 1),
            targets: [
                ProgramTarget(periodStart: date(2026, 1, 1), periodEnd: date(2027, 1, 1), metric: "clearedHa", target: 10, blockIDs: nil)
            ]
        )
        context.insert(program)
        try confirmLandRecord(world, block: world.blocks[0], hectares: 9, on: date(2026, 6, 1), in: context)

        XCTAssertTrue(
            GoalAwareRules.programPace(
                input(world, program: program), asOf: date(2027, 2, 1), calendar: calendar
            ).isEmpty,
            "A 10% shortfall is normal variation, not an interruption."
        )
    }

    // MARK: - Rotation gap

    func testRotationGapMeasuresABlockAgainstItsOwnCadence() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        let block = world.blocks[0]

        for day in [1, 15, 29] {
            try confirmHarvest(world, block: block, on: date(2026, 5, day), in: context)
        }

        // 14-day cadence; 20 days on is inside tolerance.
        XCTAssertTrue(
            GoalAwareRules.rotationGap(input(world), asOf: date(2026, 6, 18), calendar: calendar).isEmpty
        )

        let overdue = GoalAwareRules.rotationGap(
            input(world), asOf: date(2026, 7, 15), calendar: calendar
        )
        XCTAssertEqual(overdue.count, 1)
        XCTAssertEqual(overdue.first?.reason, .rotationGap)
        XCTAssertTrue(overdue.first?.title.contains("Block A") == true)
    }

    func testRotationGapNeedsAHistoryBeforeItJudges() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        try confirmHarvest(world, block: world.blocks[0], on: date(2026, 1, 1), in: context)

        XCTAssertTrue(
            GoalAwareRules.rotationGap(input(world), asOf: date(2026, 12, 1), calendar: calendar).isEmpty,
            "One harvest is not a cadence."
        )
    }

    // MARK: - Treatment follow-up

    func testTreatmentFollowUpEscalatesOnlyOnceItIsTwiceOverdue() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)

        let observation = try confirmObservation(
            world, category: .pest, on: date(2026, 5, 1), in: context
        )
        try confirmTreatment(world, linkedTo: observation, on: date(2026, 5, 2), in: context)

        XCTAssertTrue(
            GoalAwareRules.treatmentFollowUp(input(world), asOf: date(2026, 5, 8), calendar: calendar).isEmpty,
            "A week is not yet a missed follow-up."
        )

        let due = GoalAwareRules.treatmentFollowUp(
            input(world), asOf: date(2026, 5, 20), calendar: calendar
        )
        XCTAssertEqual(due.first?.severity, .info)

        let overdue = GoalAwareRules.treatmentFollowUp(
            input(world), asOf: date(2026, 6, 15), calendar: calendar
        )
        XCTAssertEqual(overdue.first?.severity, .warning)
    }

    func testAnObservationWithNoTreatmentIsNotAMissedFollowUp() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)
        _ = try confirmObservation(world, category: .pest, on: date(2026, 5, 1), in: context)

        XCTAssertTrue(
            GoalAwareRules.treatmentFollowUp(input(world), asOf: date(2026, 7, 1), calendar: calendar).isEmpty,
            "Nothing was treated, so there is nothing to re-check."
        )
    }

    // MARK: - Cost anomaly

    func testCostAnomalyNeedsARealHistoryBeforeItCallsAMonthUnusual() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)

        // Two prior months is not a norm.
        try confirmCost(world, category: .fertilizer, amount: 1_000_000, on: date(2026, 3, 5), in: context)
        try confirmCost(world, category: .fertilizer, amount: 1_000_000, on: date(2026, 4, 5), in: context)
        try confirmCost(world, category: .fertilizer, amount: 9_000_000, on: date(2026, 5, 5), in: context)

        XCTAssertTrue(
            GoalAwareRules.costAnomaly(input(world), asOf: date(2026, 5, 20), calendar: calendar).isEmpty
        )

        // A third prior month makes the sample large enough to speak.
        try confirmCost(world, category: .fertilizer, amount: 1_000_000, on: date(2026, 2, 5), in: context)
        let items = GoalAwareRules.costAnomaly(
            input(world), asOf: date(2026, 5, 20), calendar: calendar
        )
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.reason, .costAnomaly)
        XCTAssertEqual(items.first?.severity, .info)
        XCTAssertTrue(items.first?.title.contains("Fertilizer") == true)
    }

    // MARK: - Observation spike

    func testObservationSpikeComparesAgainstTheCropsOwnSeasonality() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)

        // One pest report each May in the two prior years.
        _ = try confirmObservation(world, category: .pest, on: date(2024, 5, 10), in: context)
        _ = try confirmObservation(world, category: .pest, on: date(2025, 5, 10), in: context)
        // Three this May.
        for day in [3, 12, 21] {
            _ = try confirmObservation(world, category: .pest, on: date(2026, 5, day), in: context)
        }

        let items = GoalAwareRules.observationSpike(
            input(world), asOf: date(2026, 5, 28), calendar: calendar
        )
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.reason, .observationSpike)
        XCTAssertTrue(items.first?.detail.contains("3 this May") == true)
    }

    func testASingleReportIsNeverASpike() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)
        _ = try confirmObservation(world, category: .pest, on: date(2025, 5, 10), in: context)
        _ = try confirmObservation(world, category: .pest, on: date(2026, 5, 10), in: context)

        XCTAssertTrue(
            GoalAwareRules.observationSpike(input(world), asOf: date(2026, 5, 28), calendar: calendar).isEmpty
        )
    }

    // MARK: - Baseline missing

    func testBaselineMissingSpeaksOnlyAfterAWeekAndOffersToRemoveTheModule() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        let created = date(2026, 5, 1)

        var withBoard = input(world)
        withBoard.placedModules = [ModuleID.blockBoard.rawValue]
        withBoard.specCreatedAt = created

        XCTAssertTrue(
            GoalAwareRules.baselineMissing(withBoard, asOf: date(2026, 5, 4), calendar: calendar).isEmpty,
            "A screen three days old has not had time to be filled in."
        )

        let items = GoalAwareRules.baselineMissing(
            withBoard, asOf: date(2026, 5, 20), calendar: calendar
        )
        XCTAssertEqual(items.first?.reason, .baselineMissing)
        XCTAssertTrue(items.first?.detail.contains("take the board off") == true)
        XCTAssertTrue(AttentionReason.baselineMissing.opensTuneSheet)
    }

    func testBaselineMissingStaysQuietWhenTheBoardIsNotOnTheScreen() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        var withoutBoard = input(world)
        withoutBoard.placedModules = [ModuleID.verdict.rawValue]
        withoutBoard.specCreatedAt = date(2026, 5, 1)

        XCTAssertTrue(
            GoalAwareRules.baselineMissing(withoutBoard, asOf: date(2026, 6, 1), calendar: calendar).isEmpty
        )
    }

    // MARK: - Stage transition

    func testFirstIncomeOffersTheChangeRatherThanMakingIt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)
        try confirmSale(world, amount: 12_000_000, on: date(2026, 5, 1), in: context)

        var establishment = input(world)
        establishment.placedModules = Set(
            DefaultDashboards.durianEstablishment.map(\.moduleID)
        )

        let items = GoalAwareRules.stageTransition(establishment, asOf: date(2026, 5, 20))
        XCTAssertEqual(items.first?.reason, .stageTransition)
        XCTAssertEqual(items.first?.severity, .info, "An offer is never urgent.")
        XCTAssertTrue(items.first?.detail.contains("Want this dashboard") == true)
        XCTAssertTrue(AttentionReason.stageTransition.opensTuneSheet)

        // Once the screen already tracks money, the offer stops.
        var tracking = establishment
        tracking.placedModules.insert(ModuleID.moneyInstrument.rawValue)
        XCTAssertTrue(GoalAwareRules.stageTransition(tracking, asOf: date(2026, 5, 20)).isEmpty)
    }

    func testTheDashboardIsNeverSwappedByARule() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makeDurian(in: context)
        try confirmSale(world, amount: 12_000_000, on: date(2026, 5, 1), in: context)
        try DashboardSpecStore.apply(
            modules: DefaultDashboards.durianEstablishment,
            to: world.crop, source: .seed, summary: "Seeded", in: context
        )
        let before = DashboardSpecStore.modules(for: world.crop).map(\.moduleID)

        _ = GoalAwareRules.items(input(world), asOf: date(2026, 5, 20), calendar: calendar)

        XCTAssertEqual(
            DashboardSpecStore.modules(for: world.crop).map(\.moduleID), before,
            "Rules argue; only the owner changes the screen."
        )
    }

    // MARK: - The verdict leads on what needs the owner

    func testTheVerdictOpensOnTheHighestSeverityItemAndKeepsTheMoneyBeneathIt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        let asOf = date(2026, 5, 20)
        try confirmSale(world, amount: 100_000_000, on: date(2026, 5, 3), in: context)

        let ledgers = CropLedgerPresentation.monthLedgers(
            crop: world.crop, activities: world.crop.activities, attention: [], asOf: asOf
        )
        let ledger = try XCTUnwrap(ledgers.last)
        let money = CropLedgerPresentation.verdict(for: ledger, subject: "Block D", asOf: asOf)

        let urgent = AttentionAction(
            id: "receivable-test", cropID: world.crop.id, cropName: world.crop.name,
            severity: .urgent, symbolName: "banknote",
            title: "Oil palm unpaid sale — Rp100M", rowTitle: "Oil palm unpaid",
            highlight: nil, context: "Oil palm · unpaid", payment: nil
        )
        let lead = CropLedgerPresentation.leadVerdict(
            for: ledger, subject: "Block D", asOf: asOf, actions: [urgent]
        )

        XCTAssertEqual(lead.headline, "Oil palm unpaid sale — Rp100M")
        XCTAssertTrue(lead.detail?.contains(money.headline) == true, "The month's verdict is the evidence beneath it.")
        XCTAssertTrue(lead.isAtRisk)
    }

    func testAnInfoItemNeverTakesTheLeadFromTheMoneyVerdict() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let world = try makePalm(in: context)
        let asOf = date(2026, 5, 20)
        try confirmSale(world, amount: 100_000_000, on: date(2026, 5, 3), in: context)

        let ledger = try XCTUnwrap(
            CropLedgerPresentation.monthLedgers(
                crop: world.crop, activities: world.crop.activities, attention: [], asOf: asOf
            ).last
        )
        let info = AttentionAction(
            id: "info-test", cropID: world.crop.id, cropName: world.crop.name,
            severity: .info, symbolName: "chart.line.uptrend.xyaxis",
            title: "Fuel spend is unusually high", rowTitle: "Fuel spend is unusually high",
            highlight: nil, context: "Oil palm", payment: nil
        )

        XCTAssertEqual(
            CropLedgerPresentation.leadVerdict(
                for: ledger, subject: "Block D", asOf: asOf, actions: [info]
            ).headline,
            CropLedgerPresentation.verdict(for: ledger, subject: "Block D", asOf: asOf).headline,
            "An info item earns a row, not the top of the screen."
        )
    }

    // MARK: - Support

    private struct World {
        let farm: Farm
        let crop: Crop
        let blocks: [Block]
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 8))!
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func makePalm(in context: ModelContext) throws -> World {
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "A–B")
        let blocks = [
            Block(crop: crop, label: "A", areaHa: 10, displayOrder: 0),
            Block(crop: crop, label: "B", areaHa: 10, displayOrder: 1)
        ]
        context.insert(farm)
        context.insert(crop)
        blocks.forEach(context.insert)
        try context.save()
        return World(farm: farm, crop: crop, blocks: blocks)
    }

    private func makeDurian(in context: ModelContext) throws -> World {
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(
            farm: farm, name: "Durian", type: .durian, treeCount: 320,
            currentStage: .growing, blockLabel: "Blok A"
        )
        context.insert(farm)
        context.insert(crop)
        try context.save()
        return World(farm: farm, crop: crop, blocks: [])
    }

    private func input(_ world: World, program: Program? = nil) -> GoalAwareInput {
        GoalAwareInput(
            cropID: world.crop.id,
            cropName: world.crop.name,
            cropType: world.crop.type,
            stage: world.crop.currentStage,
            goal: "Test goal",
            activities: world.crop.activities,
            blocks: world.blocks,
            program: program,
            placedModules: [],
            openGapCount: 0,
            specCreatedAt: nil
        )
    }

    @discardableResult
    private func confirm(
        _ world: World,
        type: ActivityType,
        on date: Date,
        in context: ModelContext,
        configure: (ExtractionDraft) -> Void = { _ in }
    ) throws -> Activity {
        let evidence = SourceEvidence(
            kind: .text, channel: .app, rawText: "\(type.rawValue) \(date)",
            capturedAt: date, receivedAt: date,
            contentFingerprint: "\(type.rawValue)-\(date.timeIntervalSince1970)-\(UUID().uuidString)"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: world.farm.id,
            proposedCropID: world.crop.id,
            proposedActivityType: type,
            proposedDate: date,
            confidence: .high
        )
        configure(draft)
        context.insert(evidence)
        context.insert(draft)
        return try Activity.confirm(draft: draft, in: context)
    }

    private func confirmLandRecord(
        _ world: World, block: Block, hectares: Double, on date: Date, in context: ModelContext
    ) throws {
        try confirm(world, type: .clearLand, on: date, in: context) { draft in
            draft.proposedBlockID = block.id
            draft.proposedQuantity = hectares
            draft.proposedUnit = "ha"
        }
    }

    private func confirmHarvest(
        _ world: World, block: Block, on date: Date, in context: ModelContext
    ) throws {
        try confirm(world, type: .harvest, on: date, in: context) { draft in
            draft.proposedBlockID = block.id
            draft.proposedQuantity = 1_000
            draft.proposedUnit = "kg"
        }
    }

    @discardableResult
    private func confirmObservation(
        _ world: World, category: ObservationCategory, on date: Date, in context: ModelContext
    ) throws -> Activity {
        try confirm(world, type: .observation, on: date, in: context) { draft in
            draft.proposedObservationCategory = category
        }
    }

    private func confirmTreatment(
        _ world: World, linkedTo observation: Activity, on date: Date, in context: ModelContext
    ) throws {
        try confirm(world, type: .buyInput, on: date, in: context) { draft in
            draft.proposedLinkedActivityID = observation.id
            draft.proposedCostCategory = .treatment
            draft.proposedTotalValue = 900_000
        }
    }

    private func confirmCost(
        _ world: World, category: CostCategory, amount: Int, on date: Date, in context: ModelContext
    ) throws {
        try confirm(world, type: .buyInput, on: date, in: context) { draft in
            draft.proposedCostCategory = category
            draft.proposedTotalValue = amount
        }
    }

    private func confirmSale(
        _ world: World, amount: Int, on date: Date, in context: ModelContext
    ) throws {
        try confirm(world, type: .sell, on: date, in: context) { draft in
            draft.proposedTotalValue = amount
        }
    }
}
