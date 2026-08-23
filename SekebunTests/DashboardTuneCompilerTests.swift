import SwiftData
import XCTest
@testable import Sekebun

/// CP-F invariants for re-prompting: a tune is a **diff, not a rebuild**, every
/// addition carries its reason, the validator has the last word on layout, and the
/// lead sentence and records survive any ask.
@MainActor
final class DashboardTuneCompilerTests: XCTestCase {

    func testAddingSomethingKeepsWhatIsThereAndSaysWhy() throws {
        let (crop, _) = try makeDurian()
        let current = DefaultDashboards.durianEstablishment

        let diff = DashboardTuneCompiler.compile(
            prompt: "add rainfall to observations",
            crop: crop,
            current: current,
            currentGoal: "Control cost until first harvest"
        )

        XCTAssertTrue(diff.removed.isEmpty, "An addition removes nothing.")
        XCTAssertEqual(diff.modules.last?.module, .ledgerTail)
        XCTAssertTrue(
            diff.modules.contains { $0.module == .observationSeasonality },
            "Seasonality is where rainfall by month lives."
        )
        for addition in diff.added {
            XCTAssertNotNil(
                diff.rationale[addition.moduleID],
                "\(addition.moduleID) was added without saying why."
            )
        }
    }

    func testAnExclusiveAskStripsBackButNeverTheVerdictOrTheRecords() throws {
        let (crop, _) = try makePalm()
        let current = DefaultDashboards.producingPalm

        let diff = DashboardTuneCompiler.compile(
            prompt: "I mostly care about costs now",
            crop: crop,
            current: current,
            currentGoal: "Is it paying?"
        )

        let modules = diff.modules.compactMap(\.module)
        XCTAssertTrue(modules.contains(.verdict), "The lead sentence is not negotiable.")
        XCTAssertEqual(modules.last, .ledgerTail, "Every screen still ends in its records.")
        XCTAssertTrue(modules.contains(.costBreakdown))
        XCTAssertFalse(modules.contains(.harvestRounds))
        XCTAssertEqual(diff.goal, "I mostly care about costs now")
    }

    func testARemovalDropsOnlyWhatWasNamed() throws {
        let (crop, _) = try makePalm()
        let diff = DashboardTuneCompiler.compile(
            prompt: "remove the harvest rounds",
            crop: crop,
            current: DefaultDashboards.producingPalm,
            currentGoal: "Is it paying?"
        )

        XCTAssertEqual(diff.removed.compactMap(\.module), [.harvestRounds])
        XCTAssertTrue(diff.added.isEmpty)
        XCTAssertTrue(diff.modules.contains { $0.module == .moneyInstrument })
    }

    func testTheVerdictAndRecordsSurviveAnAskToRemoveThem() throws {
        let (crop, _) = try makePalm()
        let diff = DashboardTuneCompiler.compile(
            prompt: "remove the revenue chart and the attention list",
            crop: crop,
            current: DefaultDashboards.producingPalm,
            currentGoal: "Is it paying?"
        )
        let modules = diff.modules.compactMap(\.module)
        XCTAssertTrue(modules.contains(.verdict))
        XCTAssertTrue(modules.contains(.ledgerTail))
    }

    func testAnAskThatWouldBreakTheBudgetIsTrimmedRatherThanApplied() throws {
        let (crop, _) = try makePalm()
        let crowded = [
            ModuleInstance(.verdict),
            ModuleInstance(.moneyInstrument),
            ModuleInstance(.costBreakdown),
            ModuleInstance(.ledgerTail)
        ]

        let diff = DashboardTuneCompiler.compile(
            prompt: "also show whether production funds the program",
            crop: crop,
            current: crowded,
            currentGoal: "Is it paying?"
        )

        XCTAssertEqual(
            DashboardValidator.validate(
                diff.modules,
                context: DashboardSpecStore.validationContext(for: crop)
            ),
            [],
            "The grammar, not the prompt, has the last word."
        )
        XCTAssertLessThanOrEqual(
            diff.modules.filter { $0.entry?.slot == .instrument }.count,
            DashboardSlot.instrument.budget
        )
    }

    func testEveryCompiledDiffPassesTheSameGateAManualEditDoes() throws {
        let (palm, _) = try makePalm()
        let prompts = [
            "add rainfall to observations",
            "I mostly care about costs now",
            "show me the block board and the program pace",
            "remove the harvest rounds",
            "track whether this crop is paying",
            "something the compiler has never seen"
        ]
        for prompt in prompts {
            let diff = DashboardTuneCompiler.compile(
                prompt: prompt,
                crop: palm,
                current: DefaultDashboards.producingPalm,
                currentGoal: "Is it paying?"
            )
            XCTAssertEqual(
                DashboardValidator.validate(
                    diff.modules,
                    context: DashboardSpecStore.validationContext(for: palm)
                ),
                [],
                "\"\(prompt)\" compiled into an invalid dashboard."
            )
        }
    }

    func testAnAskTheCompilerCannotReadChangesNothing() throws {
        let (crop, _) = try makePalm()
        let diff = DashboardTuneCompiler.compile(
            prompt: "make it feel nicer",
            crop: crop,
            current: DefaultDashboards.producingPalm,
            currentGoal: "Is it paying?"
        )
        XCTAssertTrue(diff.isEmpty, "Not understanding an ask is not a licence to rearrange.")
        XCTAssertEqual(
            diff.modules.map(\.moduleID),
            DefaultDashboards.producingPalm.map(\.moduleID)
        )
    }

    func testApplyingADiffAppendsARevisionRecordedAsAPrompt() throws {
        let (crop, context) = try makePalm()
        let diff = DashboardTuneCompiler.compile(
            prompt: "add the block board",
            crop: crop,
            current: DefaultDashboards.producingPalm,
            currentGoal: "Is it paying?"
        )

        try DashboardSpecStore.apply(
            modules: diff.modules,
            goal: diff.goal,
            to: crop,
            source: .prompt,
            summary: diff.changes.joined(separator: " · "),
            in: context
        )

        let spec = try XCTUnwrap(DashboardSpecStore.activeSpec(for: crop))
        XCTAssertEqual(spec.revisionHistory.last?.source, .prompt)
        XCTAssertTrue(spec.revisionHistory.last?.summary.contains("Added") == true)
        XCTAssertTrue(spec.modules.contains { $0.module == .blockBoard })
    }

    func testARePromptNeverDiscardsHistory() throws {
        let (crop, context) = try makePalm()
        try DashboardSpecStore.apply(
            modules: DefaultDashboards.producingPalm,
            to: crop, source: .seed, summary: "Seeded", in: context
        )
        let diff = DashboardTuneCompiler.compile(
            prompt: "I mostly care about costs now",
            crop: crop,
            current: DashboardSpecStore.modules(for: crop),
            currentGoal: DashboardSpecStore.goal(for: crop)
        )
        try DashboardSpecStore.apply(
            modules: diff.modules, goal: diff.goal, to: crop,
            source: .prompt, summary: diff.changes.joined(separator: " · "), in: context
        )

        let spec = try XCTUnwrap(DashboardSpecStore.activeSpec(for: crop))
        XCTAssertEqual(spec.revisionHistory.count, 2)
        let previous = try XCTUnwrap(spec.revisionHistory.first)
        XCTAssertEqual(
            previous.modulesSnapshot.map(\.moduleID),
            DefaultDashboards.producingPalm.map(\.moduleID),
            "Undo is re-applying this, so it has to still be here."
        )

        try DashboardSpecStore.revert(to: previous, crop: crop, in: context)
        XCTAssertEqual(
            DashboardSpecStore.modules(for: crop).map(\.moduleID),
            DefaultDashboards.producingPalm.map(\.moduleID)
        )
    }

    func testACompiledDiffCanNeverSelectASupersededModule() throws {
        let (crop, _) = try makeDurian()
        for prompt in ["add the investment journey", "show tree health", "durian costs"] {
            let diff = DashboardTuneCompiler.compile(
                prompt: prompt,
                crop: crop,
                current: DefaultDashboards.durianEstablishment,
                currentGoal: "Cost control"
            )
            XCTAssertFalse(
                diff.added.contains { $0.entry?.isProposable == false },
                "\"\(prompt)\" proposed a module no compiler may select."
            )
        }
    }

    // MARK: - Support

    /// The container must outlive the context it hands out: returning only the
    /// context lets the container deallocate, which invalidates every fetched model
    /// and takes the test host down rather than failing an assertion.
    private var container: ModelContainer?

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        self.container = container
        return container.mainContext
    }

    private func makePalm() throws -> (Crop, ModelContext) {
        let context = try makeContext()
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
        context.insert(farm)
        context.insert(crop)
        try context.save()
        return (crop, context)
    }

    private func makeDurian() throws -> (Crop, ModelContext) {
        let context = try makeContext()
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(
            farm: farm, name: "Durian", type: .durian, treeCount: 320,
            currentStage: .growing, blockLabel: "Blok A"
        )
        context.insert(farm)
        context.insert(crop)
        try context.save()
        return (crop, context)
    }
}
