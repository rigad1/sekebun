import XCTest
@testable import Sekebun

/// CP-B invariants: the catalog is the only source of modules, the slot grammar —
/// not the order a spec happens to be written in — decides the composition, and the
/// default specs reproduce the screens that shipped before the registry existed.
final class DashboardCatalogTests: XCTestCase {

    func testEveryModuleIDIsRegistered() {
        for id in ModuleID.allCases {
            XCTAssertNotNil(
                ModuleCatalog.entry(for: id),
                "\(id.rawValue) is renderable but missing from the catalog."
            )
        }
        XCTAssertEqual(ModuleCatalog.entries.count, ModuleID.allCases.count)
    }

    func testCatalogEntriesCarryTheirOwnEmptyStateAndReason() {
        for entry in ModuleCatalog.entries {
            XCTAssertFalse(entry.name.isEmpty, "\(entry.id.rawValue) needs an owner-facing name.")
            XCTAssertFalse(
                entry.emptyState.isEmpty,
                "\(entry.id.rawValue) must say what to do when it has nothing yet."
            )
            XCTAssertFalse(
                entry.whenUseful.isEmpty,
                "\(entry.id.rawValue) must explain when it earns its place."
            )
        }
    }

    func testTransitionalModulesAreRenderableButNeverProposable() {
        let transitional: Set<ModuleID> = [.durianJourney, .durianCosts, .durianInvestment]
        for id in transitional {
            XCTAssertEqual(ModuleCatalog.entry(for: id)?.isProposable, false)
        }
        XCTAssertTrue(
            ModuleCatalog.proposable.allSatisfy { !transitional.contains($0.id) },
            "A compiled dashboard must not be able to select a superseded module."
        )
    }

    // MARK: - Slot grammar

    func testRendererSortsADegenerateSpecBackIntoSlotOrder() {
        let scrambled = [
            ModuleInstance(.ledgerTail),
            ModuleInstance(.harvestRounds),
            ModuleInstance(.moneyInstrument),
            ModuleInstance(.attention),
            ModuleInstance(.verdict)
        ]

        XCTAssertEqual(
            ModuleCatalog.ordered(scrambled).map(\.moduleID),
            [
                ModuleID.verdict.rawValue,
                ModuleID.attention.rawValue,
                ModuleID.moneyInstrument.rawValue,
                ModuleID.harvestRounds.rawValue,
                ModuleID.ledgerTail.rawValue
            ]
        )
    }

    func testOrderingIsStableWithinASlot() {
        let sameSlot = [ModuleInstance(.harvestRounds), ModuleInstance(.ledgerTail)]
        XCTAssertEqual(
            ModuleCatalog.ordered(sameSlot + sameSlot).map(\.moduleID),
            [
                ModuleID.harvestRounds.rawValue,
                ModuleID.harvestRounds.rawValue,
                ModuleID.ledgerTail.rawValue,
                ModuleID.ledgerTail.rawValue
            ]
        )
    }

    func testUnknownModuleIDIsDroppedRatherThanTakingTheDashboardDown() {
        let spec = [
            ModuleInstance(.verdict),
            ModuleInstance(moduleID: "moduleFromANewerBuild"),
            ModuleInstance(.ledgerTail)
        ]
        let ordered = ModuleCatalog.ordered(spec)

        XCTAssertEqual(ordered.count, 2)
        XCTAssertNil(ModuleInstance(moduleID: "moduleFromANewerBuild").module)
        XCTAssertEqual(ordered.last?.module, .ledgerTail)
    }

    func testLedgerTailIsAlwaysTheLastSlot() {
        XCTAssertEqual(DashboardSlot.allCases.max(), .ledgerTail)
        XCTAssertEqual(ModuleCatalog.entry(for: .ledgerTail)?.slot, .ledgerTail)
    }

    // MARK: - Defaults

    func testProducingPalmDefaultReproducesTheShippedScreen() {
        XCTAssertEqual(
            DefaultDashboards.modules(cropType: .sawit, stage: .harvest).map(\.module),
            [.verdict, .moneyInstrument, .harvestRounds, .ledgerTail]
        )
    }

    /// The durian default has moved on to the generalized modules, but a spec
    /// persisted against the transitional ones still has to render — that is what
    /// keeping them in the catalog is for.
    func testTheSupersededDurianSpecStillRenders() {
        let legacySpec = [
            ModuleInstance(.durianJourney),
            ModuleInstance(.durianCosts),
            ModuleInstance(.durianInvestment),
            ModuleInstance(.ledgerTail)
        ]
        XCTAssertEqual(
            ModuleCatalog.ordered(legacySpec).map(\.module),
            [.durianJourney, .durianCosts, .durianInvestment, .ledgerTail]
        )
        XCTAssertFalse(
            DefaultDashboards.modules(cropType: .durian, stage: .growing)
                .compactMap(\.module)
                .contains(.durianJourney),
            "No default should still select a superseded module."
        )
    }

    func testLegacyCropsGetNoSpecAndKeepTheirLegacyScreen() {
        XCTAssertTrue(DefaultDashboards.modules(cropType: .kopi, stage: .harvest).isEmpty)
        XCTAssertTrue(DefaultDashboards.modules(cropType: .padi, stage: .growing).isEmpty)
    }

    func testDefaultSpecsAreAlreadyInSlotOrderAndWithinBudget() {
        let specs = [
            DefaultDashboards.producingPalm,
            DefaultDashboards.palmReplant,
            DefaultDashboards.durianEstablishment
        ]
        for spec in specs {
            XCTAssertEqual(
                ModuleCatalog.ordered(spec).map(\.moduleID),
                spec.map(\.moduleID),
                "A default spec should already read in the order it renders."
            )
            assertWithinBudget(spec)
            XCTAssertEqual(
                spec.filter { $0.entry?.sizeClass == .lead }.count,
                spec.contains(where: { $0.module == .verdict }) ? 1 : 0,
                "At most one hero figure per screen."
            )
        }
    }

    func testEveryDefaultSpecEndsInItsRecords() {
        let specs = [
            DefaultDashboards.producingPalm,
            DefaultDashboards.palmReplant,
            DefaultDashboards.durianEstablishment
        ]
        for spec in specs {
            XCTAssertEqual(spec.last?.module, .ledgerTail)
        }
    }

    // MARK: - Support

    private func assertWithinBudget(
        _ spec: [ModuleInstance],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let counts = spec.reduce(into: [DashboardSlot: Int]()) { counts, instance in
            guard let slot = instance.entry?.slot else { return }
            counts[slot, default: 0] += 1
        }
        for (slot, count) in counts {
            XCTAssertLessThanOrEqual(
                count,
                slot.budget,
                "Slot \(slot) holds \(count), over its budget of \(slot.budget).",
                file: file,
                line: line
            )
        }
    }
}
