import SwiftData
import XCTest
@testable import Sekebun

/// CP-D invariants: the validator is the last word on layout, a confirmed spec is
/// always valid, every accepted change appends a revision, and re-prompting or
/// re-arranging a dashboard never touches a record.
@MainActor
final class DashboardSpecTests: XCTestCase {

    // MARK: - Validator

    func testAnUnknownModuleFailsValidationRatherThanRenderingQuietly() {
        let errors = DashboardValidator.validate([
            ModuleInstance(.verdict),
            ModuleInstance(moduleID: "aModuleTheModelInvented"),
            ModuleInstance(.ledgerTail)
        ])
        XCTAssertTrue(errors.contains(.unknownModule("aModuleTheModelInvented")))
    }

    func testASupersededModuleCannotBeProposedButCanBePlacedByHand() {
        let spec = [ModuleInstance(.durianJourney), ModuleInstance(.ledgerTail)]

        XCTAssertTrue(
            DashboardValidator.validate(spec).contains(.notProposable(ModuleID.durianJourney.rawValue))
        )
        XCTAssertTrue(
            DashboardValidator.isValid(
                spec,
                context: DashboardValidationContext(allowsNonProposableModules: true)
            )
        )
    }

    func testThreeInstrumentsBreakTheBudget() {
        let errors = DashboardValidator.validate([
            ModuleInstance(.verdict),
            ModuleInstance(.moneyInstrument),
            ModuleInstance(.costBreakdown),
            ModuleInstance(.cashflowBridge),
            ModuleInstance(.ledgerTail)
        ])
        XCTAssertTrue(
            errors.contains(.slotOverBudget(slot: .instrument, count: 3, budget: 2)),
            "The grammar, not the prompt, has the last word on layout."
        )
    }

    func testADashboardMustEndInItsRecords() {
        let errors = DashboardValidator.validate([ModuleInstance(.verdict)])
        XCTAssertTrue(errors.contains(.ledgerTailMissing))
    }

    func testADuplicateModuleIsRejected() {
        let errors = DashboardValidator.validate([
            ModuleInstance(.verdict),
            ModuleInstance(.verdict),
            ModuleInstance(.ledgerTail)
        ])
        XCTAssertTrue(errors.contains(.duplicateModule(ModuleID.verdict.rawValue)))
        XCTAssertTrue(errors.contains(.tooManyLeads(2)))
    }

    func testAnEmptyCompositionIsRejected() {
        XCTAssertEqual(DashboardValidator.validate([]), [.empty])
    }

    func testEveryShippedTemplatePassesItsOwnValidator() {
        let templates: [(String, [ModuleInstance])] = [
            ("producing palm", DefaultDashboards.producingPalm),
            ("palm replant", DefaultDashboards.palmReplant),
            ("durian establishment", DefaultDashboards.durianEstablishment)
        ]
        for (name, spec) in templates {
            XCTAssertEqual(
                DashboardValidator.validate(spec),
                [],
                "The \(name) template must satisfy the grammar it falls back to."
            )
        }
    }

    func testRepairDropsWhatCannotRenderAndRestoresTheRecordsTail() {
        let repaired = DashboardValidator.repaired([
            ModuleInstance(.verdict),
            ModuleInstance(moduleID: "moduleFromANewerBuild"),
            ModuleInstance(.verdict),
            ModuleInstance(.moneyInstrument),
            ModuleInstance(.costBreakdown),
            ModuleInstance(.cashflowBridge)
        ])

        XCTAssertEqual(repaired.filter { $0.module == .verdict }.count, 1)
        XCTAssertFalse(repaired.contains { $0.module == nil })
        XCTAssertEqual(repaired.filter { $0.entry?.slot == .instrument }.count, 2)
        XCTAssertEqual(repaired.last?.module, .ledgerTail)
        XCTAssertTrue(DashboardValidator.isValid(repaired))
    }

    // MARK: - Persistence

    func testACropWithoutASpecOpensOnItsTemplate() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        XCTAssertNil(DashboardSpecStore.activeSpec(for: palm))
        XCTAssertEqual(
            DashboardSpecStore.modules(for: palm).map(\.module),
            DefaultDashboards.producingPalm.map(\.module)
        )
    }

    func testConfirmingAChangePersistsItAndAppendsARevision() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        let tuned = [
            ModuleInstance(.verdict),
            ModuleInstance(.costBreakdown),
            ModuleInstance(.ledgerTail)
        ]
        try DashboardSpecStore.apply(
            modules: tuned,
            goal: "I mostly care about costs now",
            to: palm,
            source: .manual,
            summary: "Removed Money instrument, Harvest rounds",
            in: context
        )

        let spec = try XCTUnwrap(DashboardSpecStore.activeSpec(for: palm))
        XCTAssertEqual(spec.modules.map(\.module), tuned.map(\.module))
        XCTAssertEqual(spec.goal, "I mostly care about costs now")
        XCTAssertEqual(spec.revisionHistory.count, 1)
        XCTAssertEqual(DashboardSpecStore.modules(for: palm).map(\.module), tuned.map(\.module))
    }

    func testASecondChangeAppendsRatherThanReplacingTheHistory() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        try DashboardSpecStore.apply(
            modules: [ModuleInstance(.verdict), ModuleInstance(.ledgerTail)],
            to: palm, source: .manual, summary: "First", in: context
        )
        try DashboardSpecStore.apply(
            modules: [ModuleInstance(.verdict), ModuleInstance(.costBreakdown), ModuleInstance(.ledgerTail)],
            to: palm, source: .manual, summary: "Second", in: context
        )

        let spec = try XCTUnwrap(DashboardSpecStore.activeSpec(for: palm))
        XCTAssertEqual(spec.revisionHistory.map(\.summary), ["First", "Second"])
        XCTAssertEqual(spec.revisionHistory.first?.modulesSnapshot.count, 2)
        XCTAssertEqual(try context.fetch(FetchDescriptor<DashboardSpec>()).count, 1)
    }

    func testUndoIsJustReApplyingAnEarlierRevision() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        try DashboardSpecStore.apply(
            modules: DefaultDashboards.producingPalm,
            to: palm, source: .manual, summary: "Kept the default", in: context
        )
        try DashboardSpecStore.apply(
            modules: [ModuleInstance(.verdict), ModuleInstance(.ledgerTail)],
            to: palm, source: .manual, summary: "Stripped it back", in: context
        )
        XCTAssertEqual(DashboardSpecStore.modules(for: palm).count, 2)

        let firstRevision = try XCTUnwrap(
            DashboardSpecStore.activeSpec(for: palm)?.revisionHistory.first
        )
        try DashboardSpecStore.revert(to: firstRevision, crop: palm, in: context)

        XCTAssertEqual(
            DashboardSpecStore.modules(for: palm).map(\.module),
            DefaultDashboards.producingPalm.map(\.module)
        )
        XCTAssertEqual(
            DashboardSpecStore.activeSpec(for: palm)?.revisionHistory.count, 3,
            "Reverting is itself a revision — nothing is rewritten."
        )
    }

    func testAnInvalidCompositionIsRefusedBeforeItReachesTheStore() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        XCTAssertThrowsError(
            try DashboardSpecStore.apply(
                modules: [ModuleInstance(.verdict)],
                to: palm, source: .prompt, summary: "Missing its records", in: context
            )
        )
        XCTAssertNil(DashboardSpecStore.activeSpec(for: palm))
        XCTAssertEqual(try context.fetch(FetchDescriptor<DashboardSpec>()).count, 0)
    }

    func testAStoredSpecFromAnotherBuildIsRepairedRatherThanBlankingTheScreen() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        // Written directly, bypassing the store, the way a newer build would have.
        let spec = DashboardSpec(
            crop: palm,
            goal: "From a newer build",
            modules: [
                ModuleInstance(.verdict),
                ModuleInstance(moduleID: "moduleThisBuildDoesNotHave"),
                ModuleInstance(.ledgerTail)
            ]
        )
        context.insert(spec)
        try context.save()

        let modules = DashboardSpecStore.modules(for: palm)
        XCTAssertEqual(modules.map(\.module), [.verdict, .ledgerTail])
        XCTAssertFalse(modules.contains { $0.module == nil })
    }

    func testTuningADashboardTouchesNoRecords() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (farm, palm) = try makeFarm(in: context)

        let evidence = SourceEvidence(
            kind: .text, channel: .app, rawText: "Panen 900 kg",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_000),
            contentFingerprint: "spec-untouched"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id, proposedCropID: palm.id,
            proposedActivityType: .harvest,
            proposedDate: Date(timeIntervalSince1970: 1_700_000_000),
            proposedQuantity: 900, proposedUnit: "kg", confidence: .high
        )
        context.insert(evidence)
        context.insert(draft)
        let activity = try Activity.confirm(draft: draft, in: context)
        let activityID = activity.id

        try DashboardSpecStore.apply(
            modules: [ModuleInstance(.verdict), ModuleInstance(.ledgerTail)],
            to: palm, source: .manual, summary: "Stripped back", in: context
        )

        let activities = try context.fetch(FetchDescriptor<Activity>())
        XCTAssertEqual(activities.count, 1)
        XCTAssertEqual(activities.first?.id, activityID)
        XCTAssertEqual(activities.first?.quantity, 900)
    }

    func testGoalDefaultsDescribeTheTemplateTheScreenIsActuallyOn() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let (_, palm) = try makeFarm(in: context)

        XCTAssertTrue(DashboardSpecStore.defaultGoal(for: palm).lowercased().contains("paying"))

        let program = Program(
            crop: palm, name: "Replant", kind: "replant",
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            endDate: Date(timeIntervalSince1970: 1_900_000_000),
            targets: []
        )
        context.insert(program)
        XCTAssertTrue(DashboardSpecStore.defaultGoal(for: palm).lowercased().contains("replant"))
    }

    // MARK: - Support

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func makeFarm(in context: ModelContext) throws -> (Farm, Crop) {
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(
            farm: farm, name: "Oil palm", type: .sawit,
            currentStage: .harvest, blockLabel: "Blok D"
        )
        context.insert(farm)
        context.insert(palm)
        try context.save()
        return (farm, palm)
    }
}
