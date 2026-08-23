import SwiftData
import XCTest
@testable import Sekebun

/// CP-C invariants for the seven new modules: every figure they show is a fold over
/// confirmed records, categories only sit on records that can carry them, a program
/// can never disagree with the block board, and an empty module says what is missing
/// rather than reporting zero.
@MainActor
final class DashboardModulePresentationTests: XCTestCase {

    // MARK: - Categories

    func testACategoryOnlySurvivesConfirmationOnARecordThatCanCarryIt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        context.insert(farm)
        context.insert(crop)

        // A sale carries neither category, however the draft was filled in.
        let sale = makeDraft(
            farm: farm, crop: crop, type: .sell, fingerprint: "sale-categories", in: context
        )
        sale.proposedCostCategory = .fertilizer
        sale.proposedObservationCategory = .pest
        let saleActivity = try Activity.confirm(draft: sale, in: context)
        XCTAssertNil(saleActivity.costCategory)
        XCTAssertNil(saleActivity.observationCategory)

        let purchase = makeDraft(
            farm: farm, crop: crop, type: .buyInput, fingerprint: "purchase-categories", in: context
        )
        purchase.proposedCostCategory = .treatment
        purchase.proposedObservationCategory = .pest
        let purchaseActivity = try Activity.confirm(draft: purchase, in: context)
        XCTAssertEqual(purchaseActivity.costCategory, .treatment)
        XCTAssertNil(purchaseActivity.observationCategory, "A purchase is not an observation.")

        let sighting = makeDraft(
            farm: farm, crop: crop, type: .observation, fingerprint: "observation-categories", in: context
        )
        sighting.proposedObservationCategory = .pest
        sighting.proposedCostCategory = .labor
        let sightingActivity = try Activity.confirm(draft: sighting, in: context)
        XCTAssertEqual(sightingActivity.observationCategory, .pest)
        XCTAssertNil(sightingActivity.costCategory)
    }

    func testAnUnknownStoredCategoryReadsBackAsUncategorisedRatherThanFailing() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        context.insert(farm)
        context.insert(crop)

        let draft = makeDraft(
            farm: farm, crop: crop, type: .buyInput, fingerprint: "future-category", in: context
        )
        draft.proposedCostCategoryRaw = "categoryFromANewerBuild"
        let activity = try Activity.confirm(draft: draft, in: context)

        XCTAssertEqual(activity.costCategoryRaw, "categoryFromANewerBuild")
        XCTAssertNil(activity.costCategory, "An unknown value is uncategorised, not a decode failure.")
    }

    // MARK: - Follow-up links

    func testATreatmentLinkMustPointAtAConfirmedObservationOnTheSameCrop() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let durian = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
        context.insert(farm)
        context.insert(durian)
        context.insert(palm)

        let observationDraft = makeDraft(
            farm: farm, crop: durian, type: .observation, fingerprint: "worms", in: context
        )
        observationDraft.proposedObservationCategory = .pest
        let observation = try Activity.confirm(draft: observationDraft, in: context)

        // Pointing at a record on another crop is refused.
        let wrongCrop = makeDraft(
            farm: farm, crop: palm, type: .buyInput, fingerprint: "wrong-crop-link", in: context
        )
        wrongCrop.proposedLinkedActivityID = observation.id
        XCTAssertThrowsError(try Activity.confirm(draft: wrongCrop, in: context)) { error in
            XCTAssertEqual(error as? ConfirmationError, .destinationMismatch("linked record"))
        }

        // Pointing at nothing is refused.
        let missing = makeDraft(
            farm: farm, crop: durian, type: .buyInput, fingerprint: "missing-link", in: context
        )
        missing.proposedLinkedActivityID = UUID()
        XCTAssertThrowsError(try Activity.confirm(draft: missing, in: context)) { error in
            XCTAssertEqual(error as? ConfirmationError, .destinationMissing("linked record"))
        }

        // The real follow-up is accepted and keeps the link.
        let treatment = makeDraft(
            farm: farm, crop: durian, type: .buyInput, fingerprint: "treatment-link", in: context
        )
        treatment.proposedLinkedActivityID = observation.id
        treatment.proposedTotalValue = 1_200_000
        treatment.proposedCostCategory = .treatment
        let confirmed = try Activity.confirm(draft: treatment, in: context)
        XCTAssertEqual(confirmed.linkedActivityID, observation.id)
    }

    // MARK: - Pest watch

    func testPestWatchPairsAnObservationWithItsLinkedTreatmentAndFoldsAwayWhenChecked() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)
        let durian = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Crop>()).first { $0.type == .durian }
        )

        let watch = ObservationPresentation.pestWatch(
            activities: durian.activities,
            blocks: durian.blocks,
            asOf: CP1Fixtures.asOfDate
        )

        XCTAssertFalse(watch.isEmpty)
        let treated = try XCTUnwrap(
            (watch.open + watch.resolved).first { $0.hasTreatment }
        )
        XCTAssertEqual(treated.category, .pest)
        XCTAssertEqual(treated.treatmentCost, 1_200_000)
        XCTAssertNotNil(treated.resolvedOn, "A later sighting is what closes an item.")

        XCTAssertTrue(
            watch.open.allSatisfy { !$0.isResolved },
            "An item is either open or resolved, never both."
        )
    }

    func testAnObservationWithoutACategoryNeverReachesTheWatchlist() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        context.insert(farm)
        context.insert(crop)

        let draft = makeDraft(
            farm: farm, crop: crop, type: .observation, fingerprint: "uncategorised", in: context
        )
        _ = try Activity.confirm(draft: draft, in: context)

        let watch = ObservationPresentation.pestWatch(
            activities: crop.activities,
            asOf: Date(timeIntervalSince1970: 1_700_100_000)
        )
        XCTAssertTrue(watch.isEmpty, "Unassigned is safer than filing it under pest.")
    }

    // MARK: - Seasonality

    func testSeasonalityFoldsYearsTogetherAndReportsHowMany() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)
        let durian = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Crop>()).first { $0.type == .durian }
        )

        let seasonality = ObservationPresentation.seasonality(
            activities: durian.activities,
            asOf: CP1Fixtures.asOfDate
        )

        XCTAssertFalse(seasonality.isEmpty)
        XCTAssertGreaterThanOrEqual(seasonality.yearsCovered, 2, "The demo spans more than one year.")
        XCTAssertTrue(seasonality.categories.contains(.rain))
        XCTAssertTrue(seasonality.categories.contains(.pest))
        XCTAssertEqual(
            seasonality.cells.count,
            seasonality.categories.count * 12,
            "Every present category gets a full twelve-month row."
        )
        XCTAssertEqual(seasonality.intensity(month: 1, category: .rain) <= 1, true)
    }

    // MARK: - Cost breakdown

    func testCostBreakdownSumsToTheSameTotalAsTheAnalyticsItReadsFrom() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)
        let durian = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Crop>()).first { $0.type == .durian }
        )
        let months = FarmAnalytics.monthlyPerformance(
            for: durian.id,
            activities: durian.activities,
            through: CP1Fixtures.asOfDate
        ).map(\.month)

        let breakdown = CostBreakdownPresentation.breakdown(
            activities: durian.activities,
            months: months
        )
        let expected = FarmAnalytics.monthlyPerformance(
            for: durian.id,
            activities: durian.activities,
            through: CP1Fixtures.asOfDate
        ).reduce(0) { $0 + $1.costs }

        XCTAssertEqual(breakdown.total, expected, "The breakdown must not invent or lose money.")
        XCTAssertFalse(breakdown.presentCategories.isEmpty)
        XCTAssertEqual(
            breakdown.presentCategories.count,
            Set(breakdown.presentCategories).count,
            "A category appears once in the legend."
        )
    }

    func testUncategorisedSpendIsItsOwnBucketRatherThanBeingFiledUnderOther() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        context.insert(farm)
        context.insert(crop)

        let draft = makeDraft(
            farm: farm, crop: crop, type: .buyInput, fingerprint: "uncategorised-cost", in: context
        )
        draft.proposedTotalValue = 500_000
        let activity = try Activity.confirm(draft: draft, in: context)

        let breakdown = CostBreakdownPresentation.breakdown(
            activities: [activity],
            months: [FarmAnalytics.localCalendar.startOfDay(for: activity.date)]
        )
        XCTAssertEqual(breakdown.presentCategories, [nil])
        XCTAssertNotEqual(breakdown.presentCategories, [.misc])
        XCTAssertEqual(breakdown.total(for: nil), 500_000)
    }

    // MARK: - Block board

    func testBlockBoardSegmentsPartitionEachBlockAndNameTheOnesAwaitingABaseline() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "A–B")
        let blockA = Block(crop: palm, label: "A", areaHa: 10, displayOrder: 0)
        let blockB = Block(crop: palm, label: "B", areaHa: 10, displayOrder: 1)
        for model in [farm as any PersistentModel, palm, blockA, blockB] { context.insert(model) }

        let clearing = makeDraft(
            farm: farm, crop: palm, type: .clearLand, fingerprint: "board-clear", in: context
        )
        clearing.proposedBlockID = blockA.id
        clearing.proposedQuantity = 3
        clearing.proposedUnit = "ha"
        clearing.proposedTotalValue = 12_400_000
        _ = try Activity.confirm(draft: clearing, in: context)

        let summary = BlockBoardPresentation.summary(
            blocks: [blockA, blockB],
            activities: palm.activities,
            asOf: Date(timeIntervalSince1970: 1_700_100_000)
        )

        let cellA = try XCTUnwrap(summary.cells.first { $0.label == "A" })
        XCTAssertEqual(cellA.state.clearedHa, 3, accuracy: 0.0001)
        XCTAssertEqual(cellA.costToDate, 12_400_000)
        XCTAssertTrue(BlockBoardPresentation.detailLine(for: cellA).contains("3 / 10 ha cleared"))

        XCTAssertEqual(summary.blocksAwaitingBaseline, ["B"])
        let cellB = try XCTUnwrap(summary.cells.first { $0.label == "B" })
        XCTAssertEqual(
            BlockBoardPresentation.emptyPrompt(for: cellB),
            "No land records yet for Block B — say how much is cleared."
        )
        XCTAssertEqual(summary.total.areaHa, 20, accuracy: 0.0001)
        XCTAssertEqual(summary.total.clearedHa, 3, accuracy: 0.0001)
    }

    // MARK: - Program

    func testProgramProgressReadsTheSameActualsAsTheBlockBoard() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "A–B")
        let blockA = Block(crop: palm, label: "A", areaHa: 10, displayOrder: 0)
        let blockB = Block(crop: palm, label: "B", areaHa: 10, displayOrder: 1)
        for model in [farm as any PersistentModel, palm, blockA, blockB] { context.insert(model) }

        let year1Start = date(2026, 1, 1)
        let year2Start = date(2027, 1, 1)
        let program = Program(
            crop: palm,
            name: "Replant 20 ha over 2 years",
            kind: "replant",
            startDate: year1Start,
            endDate: date(2028, 1, 1),
            targets: [
                ProgramTarget(periodStart: year1Start, periodEnd: year2Start, metric: "clearedHa", target: 10, blockIDs: nil),
                ProgramTarget(periodStart: year2Start, periodEnd: date(2028, 1, 1), metric: "clearedHa", target: 10, blockIDs: nil)
            ]
        )
        context.insert(program)

        let clearing = makeDraft(
            farm: farm, crop: palm, type: .clearLand, fingerprint: "program-clear",
            date: date(2026, 6, 1), in: context
        )
        clearing.proposedBlockID = blockA.id
        clearing.proposedQuantity = 6
        clearing.proposedUnit = "ha"
        _ = try Activity.confirm(draft: clearing, in: context)

        let asOf = date(2026, 9, 1)
        let progress = ProgramPresentation.progress(
            program: program,
            blocks: [blockA, blockB],
            activities: palm.activities,
            asOf: asOf
        )
        let board = BlockBoardPresentation.summary(
            blocks: [blockA, blockB],
            activities: palm.activities,
            asOf: asOf
        )

        XCTAssertEqual(progress.cumulativeActual, board.total.clearedHa, accuracy: 0.0001)
        XCTAssertEqual(progress.periods.count, 2)
        XCTAssertEqual(progress.periods[0].actual, 6, accuracy: 0.0001)
        XCTAssertEqual(progress.periods[0].target, 10, accuracy: 0.0001)
        XCTAssertTrue(progress.isBehind, "6 of 10 hectares partway through year one is behind.")
    }

    func testProgramTargetEditsAppendAVersionRatherThanReplacingThePlan() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "A")
        context.insert(farm)
        context.insert(palm)

        let original = [
            ProgramTarget(
                periodStart: date(2026, 1, 1), periodEnd: date(2027, 1, 1),
                metric: "clearedHa", target: 10, blockIDs: nil
            )
        ]
        let program = Program(
            crop: palm, name: "Replant", kind: "replant",
            startDate: date(2026, 1, 1), endDate: date(2027, 1, 1),
            targets: original
        )
        context.insert(program)

        program.reviseTargets(
            [
                ProgramTarget(
                    periodStart: date(2026, 1, 1), periodEnd: date(2027, 1, 1),
                    metric: "clearedHa", target: 14, blockIDs: nil
                )
            ],
            summary: "Raised year-one target to 14 ha"
        )

        XCTAssertEqual(program.targets.first?.target, 14)
        XCTAssertEqual(program.revisionHistory.count, 2)
        XCTAssertEqual(program.revisionHistory.first?.targets.first?.target, 10)
        XCTAssertEqual(program.revisionHistory.last?.summary, "Raised year-one target to 14 ha")
    }

    func testCashflowBridgeComparesProductionIncomeWithProgramSpendOnly() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "A")
        let block = Block(crop: palm, label: "A", areaHa: 10)
        for model in [farm as any PersistentModel, palm, block] { context.insert(model) }

        let program = Program(
            crop: palm, name: "Replant", kind: "replant",
            startDate: date(2026, 1, 1), endDate: date(2027, 1, 1),
            targets: [
                ProgramTarget(
                    periodStart: date(2026, 1, 1), periodEnd: date(2027, 1, 1),
                    metric: "clearedHa", target: 10, blockIDs: nil
                )
            ]
        )
        context.insert(program)

        let sale = makeDraft(
            farm: farm, crop: palm, type: .sell, fingerprint: "bridge-sale",
            date: date(2026, 3, 1), in: context
        )
        sale.proposedTotalValue = 100_000_000
        _ = try Activity.confirm(draft: sale, in: context)

        let clearing = makeDraft(
            farm: farm, crop: palm, type: .clearLand, fingerprint: "bridge-clear",
            date: date(2026, 4, 1), in: context
        )
        clearing.proposedBlockID = block.id
        clearing.proposedQuantity = 4
        clearing.proposedUnit = "ha"
        clearing.proposedTotalValue = 40_000_000
        _ = try Activity.confirm(draft: clearing, in: context)

        // Routine spend that has nothing to do with the program.
        let routine = makeDraft(
            farm: farm, crop: palm, type: .fertilize, fingerprint: "bridge-routine",
            date: date(2026, 5, 1), in: context
        )
        routine.proposedTotalValue = 60_000_000
        _ = try Activity.confirm(draft: routine, in: context)

        let bridge = ProgramPresentation.cashflowBridge(
            program: program,
            activities: palm.activities,
            asOf: date(2026, 9, 1)
        )

        XCTAssertEqual(bridge.totalIncome, 100_000_000)
        XCTAssertEqual(
            bridge.totalProgramSpend, 40_000_000,
            "Routine fertilizer is not program spend."
        )
        XCTAssertEqual(try XCTUnwrap(bridge.coverage), 2.5, accuracy: 0.0001)
    }

    // MARK: - Milestone

    func testMilestoneCountsDownAndReportsTreesStanding() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)
        let durian = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Crop>()).first { $0.type == .durian }
        )

        let summary = MilestonePresentation.summary(
            crop: durian,
            activities: durian.activities,
            asOf: CP1Fixtures.asOfDate
        )

        XCTAssertTrue(summary.hasTarget)
        XCTAssertGreaterThan(try XCTUnwrap(summary.daysRemaining), 0)
        XCTAssertGreaterThan(summary.investedToDate, 0)
        XCTAssertEqual(summary.treesPlanted, 320)
        XCTAssertGreaterThan(summary.treesLost, 0, "The demo records dead trees.")
        XCTAssertEqual(
            summary.treesStanding,
            320 - summary.treesLost + summary.treesReplaced
        )
        XCTAssertTrue(
            MilestonePresentation.countdownLabel(summary, asOf: CP1Fixtures.asOfDate).contains("away")
        )
    }

    func testMilestoneWithoutAnEstimateSaysSoRatherThanDrawingAPosition() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        context.insert(farm)
        context.insert(crop)

        let summary = MilestonePresentation.summary(
            crop: crop,
            activities: [],
            asOf: Date(timeIntervalSince1970: 1_700_000_000)
        )
        XCTAssertFalse(summary.hasTarget)
        XCTAssertNil(summary.progress)
        XCTAssertEqual(
            MilestonePresentation.countdownLabel(summary, asOf: Date(timeIntervalSince1970: 1_700_000_000)),
            "No estimate recorded"
        )
    }

    // MARK: - Defaults

    func testEveryNewModuleIsRegisteredAndProposable() {
        let newModules: [ModuleID] = [
            .blockBoard, .programProgress, .cashflowBridge,
            .costBreakdown, .pestWatch, .observationSeasonality, .milestone
        ]
        for id in newModules {
            let entry = ModuleCatalog.entry(for: id)
            XCTAssertNotNil(entry, "\(id.rawValue) is missing from the catalog.")
            XCTAssertEqual(entry?.isProposable, true)
        }
    }

    func testDurianDefaultNowUsesTheGeneralizedModules() {
        let modules = DefaultDashboards.modules(cropType: .durian, stage: .growing).compactMap(\.module)
        XCTAssertTrue(modules.contains(.milestone))
        XCTAssertTrue(modules.contains(.costBreakdown))
        XCTAssertTrue(modules.contains(.pestWatch))
        XCTAssertTrue(modules.contains(.observationSeasonality))
        XCTAssertFalse(
            modules.contains(where: { [.durianJourney, .durianCosts, .durianInvestment].contains($0) }),
            "The transitional modules are superseded once the generalized ones exist."
        )
    }

    func testReplantTemplateStaysWithinTheLayoutBudget() {
        let spec = DefaultDashboards.palmReplant
        var counts: [DashboardSlot: Int] = [:]
        for instance in spec {
            guard let slot = instance.entry?.slot else {
                return XCTFail("\(instance.moduleID) is not in the catalog.")
            }
            counts[slot, default: 0] += 1
        }
        for (slot, count) in counts {
            XCTAssertLessThanOrEqual(count, slot.budget, "Slot \(slot) is over budget.")
        }
        XCTAssertEqual(spec.last?.module, .ledgerTail)
    }

    func testAPalmCropWithAProgramOpensOnTheReplantScreen() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "A")
        context.insert(farm)
        context.insert(palm)

        XCTAssertEqual(DefaultDashboards.modules(for: palm).map(\.module), DefaultDashboards.producingPalm.map(\.module))

        let program = Program(
            crop: palm, name: "Replant", kind: "replant",
            startDate: date(2026, 1, 1), endDate: date(2030, 1, 1), targets: []
        )
        context.insert(program)

        XCTAssertEqual(DefaultDashboards.modules(for: palm).map(\.module), DefaultDashboards.palmReplant.map(\.module))
    }

    // MARK: - Support

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 8))!
    }

    @discardableResult
    private func makeDraft(
        farm: Farm,
        crop: Crop,
        type: ActivityType,
        fingerprint: String,
        date: Date = Date(timeIntervalSince1970: 1_700_000_000),
        in context: ModelContext
    ) -> ExtractionDraft {
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: fingerprint,
            capturedAt: date,
            receivedAt: date,
            contentFingerprint: fingerprint
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: type,
            proposedDate: date,
            confidence: .high
        )
        context.insert(evidence)
        context.insert(draft)
        return draft
    }
}
