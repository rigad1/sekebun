import SwiftData
import XCTest
@testable import Sekebun

/// CP-E invariants: a prompt compiles into a **proposal**, never state; every number
/// in that proposal was written in the prompt; what the prompt could not say becomes
/// a question rather than a guess; and a confirmed baseline is an ordinary record
/// whose evidence is the owner's own words.
@MainActor
final class FarmScaffoldTests: XCTestCase {

    private let replantPrompt = """
    We're replanting the palm farm. 50 hectares zoned into 5 blocks of 10 ha (A–E). \
    Right now we're clearing. I want to see clearing progress and clearing cost per block. \
    Over the next 4 years I'll replant block by block while the old trees in the other \
    blocks keep producing — that income funds the clearing.
    """

    private let durianPrompt = """
    The durian has been growing two years; first harvest expected in 3 more. Until then \
    it's fertilizer, labor, treatment, replacement of dead trees. I want cost control and \
    pest and disease watch.
    """

    // MARK: - The palm replant narrative

    func testTheReplantPromptProposesTheStructureTheOwnerDescribed() {
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)

        let crop = try? XCTUnwrap(proposal.crops.first)
        XCTAssertEqual(crop?.type, .sawit)
        XCTAssertEqual(crop?.stage, .preparation, "\"we're clearing\" is preparation, not harvest.")
        XCTAssertEqual(crop?.areaHa, 50)

        XCTAssertEqual(proposal.blocks.count, 5)
        XCTAssertEqual(proposal.blocks.map(\.label), ["A", "B", "C", "D", "E"])
        XCTAssertTrue(proposal.blocks.allSatisfy { $0.areaHa == 10 })
        XCTAssertEqual(proposal.totalAreaHa, 50, accuracy: 0.0001)
    }

    func testTheReplantPromptProposesAFourYearProgramWithPerPeriodTargets() throws {
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        let program = try XCTUnwrap(proposal.program)

        XCTAssertEqual(program.kind, "replant")
        XCTAssertTrue(program.name.contains("4 years"))
        XCTAssertEqual(program.targets.count, 4)
        XCTAssertEqual(try XCTUnwrap(program.targets.first).target, 12.5, accuracy: 0.0001)
        XCTAssertEqual(program.targets.first?.metric, ProgramTarget.Metric.replantedHa.rawValue)
    }

    func testTheReplantPromptProposesTheReplantDashboard() {
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        let modules = proposal.dashboard.modules.compactMap(\.module)

        XCTAssertTrue(modules.contains(.blockBoard))
        XCTAssertTrue(modules.contains(.programProgress))
        XCTAssertTrue(modules.contains(.cashflowBridge))
        XCTAssertEqual(modules.last, .ledgerTail)
        XCTAssertEqual(
            DashboardValidator.validate(proposal.dashboard.modules), [],
            "A compiled dashboard must pass the same gate a manual one does."
        )
    }

    func testTheReplantPromptAsksRatherThanAssumingWhatItCannotKnow() {
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        let questions = proposal.dataGaps.map(\.question)

        XCTAssertTrue(
            questions.contains("How much of each block is already cleared?"),
            "How much land is already cleared is a question, not a guess."
        )
        XCTAssertTrue(questions.contains("Which blocks are still producing?"))
        XCTAssertLessThanOrEqual(
            proposal.dataGaps.count, 3,
            "One card per zone would be the form these cards replace."
        )
        XCTAssertTrue(
            proposal.baselines.isEmpty,
            "The prompt states no amounts per block, so no baseline is created."
        )
    }

    func testEveryModuleInAProposalCarriesItsOwnReason() {
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        for instance in proposal.dashboard.modules {
            XCTAssertNotNil(
                proposal.dashboard.rationale[instance.moduleID],
                "\(instance.moduleID) was added without saying why."
            )
        }
    }

    func testTheGoalIsTheOwnersOwnSentence() {
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        XCTAssertTrue(
            proposal.dashboard.goal.lowercased().contains("clearing"),
            "The goal should read back the owner's words: \(proposal.dashboard.goal)"
        )
    }

    // MARK: - The durian narrative

    func testTheDurianPromptProposesTheEstablishmentDashboardAndACountdown() throws {
        let proposal = FarmScaffoldCompiler.compile(prompt: durianPrompt, asOf: asOf)
        let crop = try XCTUnwrap(proposal.crops.first)

        XCTAssertEqual(crop.type, .durian)
        XCTAssertEqual(crop.stage, .growing)
        let firstHarvest = try XCTUnwrap(crop.estimatedHarvestDate)
        XCTAssertEqual(
            Calendar(identifier: .gregorian).dateComponents([.year], from: asOf, to: firstHarvest).year,
            3
        )

        let modules = proposal.dashboard.modules.compactMap(\.module)
        XCTAssertTrue(modules.contains(.costBreakdown))
        XCTAssertTrue(modules.contains(.pestWatch))
        XCTAssertTrue(modules.contains(.milestone))
        XCTAssertNil(proposal.program, "Nothing in this prompt describes a multi-year program.")
    }

    func testTheDurianPromptAsksForTheTreeCountItWasNeverGiven() {
        let proposal = FarmScaffoldCompiler.compile(prompt: durianPrompt, asOf: asOf)
        XCTAssertNil(proposal.crops.first?.treeCount)
        XCTAssertTrue(proposal.dataGaps.contains { $0.question == "How many trees are planted?" })
    }

    // MARK: - Reading only what is written

    func testAnAreaWithoutAUnitIsNotReadAsHectares() {
        let proposal = FarmScaffoldCompiler.compile(
            prompt: "Oil palm farm, about 40, harvesting now.",
            asOf: asOf
        )
        XCTAssertNil(proposal.crops.first?.areaHa, "Unassigned is safer than a wrong area.")
        XCTAssertTrue(proposal.blocks.isEmpty)
    }

    func testAStatedBaselineBecomesAProposedBaselineWithTheOwnersWords() throws {
        let prompt = """
        Replanting the palm farm, 20 hectares in 2 blocks of 10 ha (A–B). Block A is \
        already 30% cleared. Over the next 2 years I'll replant.
        """
        let proposal = FarmScaffoldCompiler.compile(prompt: prompt, asOf: asOf)
        let baseline = try XCTUnwrap(proposal.baselines.first)

        XCTAssertEqual(proposal.baselines.count, 1, "Only Block A was stated.")
        XCTAssertEqual(baseline.value, 3, accuracy: 0.0001, "30% of 10 ha.")
        XCTAssertEqual(baseline.metric, ProgramTarget.Metric.clearedHa.rawValue)
        XCTAssertTrue(baseline.quotedSpan.lowercased().contains("block a"))

        // The answered block no longer carries a question; the one that is left is
        // named, because there is only one still to ask about.
        let questions = proposal.dataGaps.map(\.question)
        XCTAssertTrue(questions.contains("How much of Block B is already cleared?"))
        XCTAssertFalse(questions.contains { $0.contains("Block A") })
    }

    func testTemplatesEachCompileIntoAValidProposal() {
        for template in FarmScaffoldCompiler.templates {
            let proposal = FarmScaffoldCompiler.compile(prompt: template.prompt, asOf: asOf)
            XCTAssertEqual(
                DashboardValidator.validate(proposal.dashboard.modules), [],
                "The \(template.title) template must compile into a valid dashboard."
            )
            XCTAssertFalse(proposal.crops.isEmpty)
        }
    }

    // MARK: - Confirmation

    func testConfirmingAScaffoldCreatesEverythingInOneTransaction() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let prompt = """
        Replanting the palm farm, 20 hectares in 2 blocks of 10 ha (A–B). Block A is \
        already 30% cleared. Over the next 2 years I'll replant.
        """
        let proposal = FarmScaffoldCompiler.compile(prompt: prompt, asOf: asOf)

        let result = try FarmScaffoldApplier.apply(proposal, in: context, at: asOf)

        XCTAssertEqual(try context.fetch(FetchDescriptor<Farm>()).count, 1)
        XCTAssertEqual(result.crops.count, 1)
        XCTAssertEqual(result.blocks.map(\.label), ["A", "B"])
        XCTAssertNotNil(result.program)
        XCTAssertEqual(result.spec.modules.compactMap(\.module).last, .ledgerTail)
        XCTAssertEqual(DashboardSpecStore.modules(for: result.crops[0]).count, result.spec.modules.count)
    }

    func testABaselineIsAnOrdinaryConfirmedRecordWhoseEvidenceIsThePrompt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let prompt = """
        Replanting the palm farm, 20 hectares in 2 blocks of 10 ha (A–B). Block A is \
        already 30% cleared. Over the next 2 years I'll replant.
        """
        let proposal = FarmScaffoldCompiler.compile(prompt: prompt, asOf: asOf)
        let result = try FarmScaffoldApplier.apply(proposal, in: context, at: asOf)

        let activity = try XCTUnwrap(result.baselineActivities.first)
        XCTAssertEqual(activity.activityType, .clearLand)
        XCTAssertEqual(activity.quantity, 3)
        XCTAssertEqual(activity.unit, "ha")
        XCTAssertEqual(activity.blockID, result.blocks.first { $0.label == "A" }?.id)
        XCTAssertEqual(activity.evidence?.rawText, proposal.prompt, "Provenance is the owner's own words.")
        XCTAssertTrue(activity.notes?.contains("Baseline — owner stated at setup") == true)

        // The board reads the baseline like any other record.
        let board = BlockBoardPresentation.summary(
            blocks: result.blocks,
            activities: result.crops[0].activities,
            asOf: asOf
        )
        XCTAssertEqual(board.total.clearedHa, 3, accuracy: 0.0001)
        XCTAssertEqual(board.blocksAwaitingBaseline, ["B"])
    }

    func testAnUnansweredGapCreatesNothingAndStaysAQuestion() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        let result = try FarmScaffoldApplier.apply(proposal, in: context, at: asOf)

        XCTAssertTrue(
            result.baselineActivities.isEmpty,
            "A gap the owner has not answered creates no record."
        )
        let open = DataGapPresentation.open(for: result.crops[0], asOf: asOf)
        XCTAssertFalse(open.isEmpty)
        XCTAssertTrue(open.contains { $0.id == "cleared-baseline" })
    }

    func testAGapClosesWhenARecordAnswersItRatherThanWhenSomeoneDismissesIt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        let result = try FarmScaffoldApplier.apply(proposal, in: context, at: asOf)
        let crop = result.crops[0]
        let blockA = try XCTUnwrap(result.blocks.first { $0.label == "A" })

        XCTAssertTrue(
            DataGapPresentation.open(for: crop, asOf: asOf).contains { $0.id == "cleared-baseline" }
        )

        let evidence = SourceEvidence(
            kind: .text, channel: .app,
            rawText: "Blok A land clearing selesai 3 hektar, upah 4.5jt",
            capturedAt: asOf, receivedAt: asOf, contentFingerprint: "gap-answer"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: result.farm.id,
            proposedCropID: crop.id,
            proposedBlockID: blockA.id,
            proposedActivityType: .clearLand,
            proposedDate: asOf,
            proposedQuantity: 3,
            proposedUnit: "ha",
            proposedTotalValue: 4_500_000,
            confidence: .high
        )
        context.insert(evidence)
        context.insert(draft)
        _ = try Activity.confirm(draft: draft, in: context)

        let open = DataGapPresentation.open(for: crop, asOf: asOf)
        XCTAssertFalse(
            open.contains { $0.id == "cleared-baseline" },
            "The record answered the question, so the question is gone."
        )
        // The blocks still waiting are named by the board's own empty states rather
        // than by a second stack of cards.
        let board = BlockBoardPresentation.summary(
            blocks: result.blocks, activities: crop.activities, asOf: asOf
        )
        XCTAssertEqual(board.blocksAwaitingBaseline, ["B", "C", "D", "E"])
    }

    func testAFailedScaffoldLeavesNothingBehind() throws {
        let container = try makeContainer()
        let context = container.mainContext
        var proposal = FarmScaffoldCompiler.compile(prompt: replantPrompt, asOf: asOf)
        // A dashboard that breaks the grammar must not be able to create a farm.
        proposal.dashboard.modules = [ModuleInstance(.verdict)]

        XCTAssertThrowsError(try FarmScaffoldApplier.apply(proposal, in: context, at: asOf))
        XCTAssertEqual(try context.fetch(FetchDescriptor<Farm>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Block>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Activity>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<DashboardSpec>()).count, 0)
    }

    // MARK: - Support

    private var asOf: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar.date(from: DateComponents(year: 2026, month: 8, day: 16, hour: 9))!
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }
}
