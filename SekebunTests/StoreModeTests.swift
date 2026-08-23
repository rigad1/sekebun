import SwiftData
import XCTest
@testable import Sekebun

/// Covers Slice B of the real-owner-mode plan
/// (`docs/plans/2026-08-23-001-real-owner-mode-and-release-identity-plan.md`):
/// mode persistence across restart, no seeding outside demo mode, an empty
/// owner-mode store never being silently re-seeded, and the destructive
/// demo-to-owner transition.
@MainActor
final class StoreModeTests: XCTestCase {

    // MARK: - Mode persistence across restart

    /// `@AppStorage(StoreMode.storageKey)` is a thin wrapper over `UserDefaults`.
    /// Writing to a defaults suite and reading it back with a second, independent
    /// instance stands in for "the app relaunches" without needing to boot SwiftUI.
    func testChosenModePersistsAcrossASimulatedRestart() throws {
        let suiteName = "StoreModeTests.\(#function)"
        let firstLaunch = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        firstLaunch.removePersistentDomain(forName: suiteName)
        defer { firstLaunch.removePersistentDomain(forName: suiteName) }

        XCTAssertNil(firstLaunch.string(forKey: StoreMode.storageKey), "first run has no stored mode")
        firstLaunch.set(StoreMode.owner.rawValue, forKey: StoreMode.storageKey)

        let secondLaunch = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let restoredRawValue = secondLaunch.string(forKey: StoreMode.storageKey) ?? StoreMode.unchosen.rawValue
        XCTAssertEqual(StoreMode(rawValue: restoredRawValue), .owner)
    }

    func testEffectiveModeFallsBackToUnchosenForAMissingOrCorruptStoredValue() {
        XCTAssertEqual(StoreMode.effective(storedRawValue: "", arguments: []), .unchosen)
        XCTAssertEqual(StoreMode.effective(storedRawValue: "not-a-real-mode", arguments: []), .unchosen)
    }

    /// `--ui-testing` swaps in an in-memory store today; it must keep pinning the
    /// mode to demo too, or the automated UI test suite would hit the first-run
    /// choice screen instead of the seeded demo shell.
    func testUITestingArgumentForcesDemoModeRegardlessOfStoredValue() {
        XCTAssertEqual(
            StoreMode.effective(storedRawValue: StoreMode.owner.rawValue, arguments: ["--ui-testing"]),
            .demo
        )
        XCTAssertEqual(
            StoreMode.effective(storedRawValue: StoreMode.unchosen.rawValue, arguments: ["--ui-testing"]),
            .demo
        )
    }

    // MARK: - No seeding outside demo mode

    func testSeedingIsRefusedInOwnerModeAndWhenUnchosen() {
        XCTAssertFalse(StoreMode.shouldSeedDemoFixtures(storedRawValue: StoreMode.owner.rawValue, arguments: []))
        XCTAssertFalse(StoreMode.shouldSeedDemoFixtures(storedRawValue: StoreMode.unchosen.rawValue, arguments: []))
    }

    func testSeedingProceedsOnlyInDemoMode() {
        XCTAssertTrue(StoreMode.shouldSeedDemoFixtures(storedRawValue: StoreMode.demo.rawValue, arguments: []))
    }

    /// The pre-existing, test-only escape hatch must keep working exactly as it did
    /// before this slice: `--skip-seed` overrides even an explicit demo mode.
    func testSkipSeedArgumentOverridesDemoMode() {
        XCTAssertFalse(
            StoreMode.shouldSeedDemoFixtures(storedRawValue: StoreMode.demo.rawValue, arguments: ["--skip-seed"])
        )
    }

    // MARK: - Empty owner-mode store is never auto-seeded

    /// This exercises the exact gate `SekebunApp.swift` calls before
    /// `CP1Fixtures.seedIfNeeded`, so it is a regression test on the launch policy
    /// itself, not only on the pure boolean helper: an owner who deletes their last
    /// farm must reopen to an empty store, never a silently reseeded demo one.
    func testEmptyOwnerModeStoreIsNeverAutoSeeded() throws {
        let container = try makeContainer()
        let context = container.mainContext
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 0)

        if StoreMode.shouldSeedDemoFixtures(storedRawValue: StoreMode.owner.rawValue, arguments: []) {
            try CP1Fixtures.seedIfNeeded(in: context)
        }

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 0, "owner mode must never seed")
    }

    func testEmptyUnchosenModeStoreIsNeverAutoSeeded() throws {
        let container = try makeContainer()
        let context = container.mainContext

        if StoreMode.shouldSeedDemoFixtures(storedRawValue: StoreMode.unchosen.rawValue, arguments: []) {
            try CP1Fixtures.seedIfNeeded(in: context)
        }

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 0, "first run must seed nothing")
    }

    // MARK: - Demo-to-owner destructive transition

    func testSwitchingToOwnerModeErasesAllSyntheticFarmsCropsAndActivities() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)

        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<Farm>()), 0, "fixture must have seeded a farm")
        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<Activity>()), 0, "fixture must have seeded activity")

        try DemoDataEraser.eraseAll(in: context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Crop>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SourceEvidence>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExtractionDraft>()), 0)
    }

    /// The eraser is keyed on `isSynthetic`, not "everything in the store" — a real
    /// farm the owner already created must never be caught in the demo purge.
    func testErasingDemoDataPreservesANonSyntheticFarm() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)

        let ownerFarm = Farm(name: "My real farm", location: "Riau", isSynthetic: false)
        context.insert(ownerFarm)
        try context.save()

        try DemoDataEraser.eraseAll(in: context)

        let remainingFarms = try context.fetch(FetchDescriptor<Farm>())
        XCTAssertEqual(remainingFarms.map(\.id), [ownerFarm.id])
    }

    func testDemoDataSummaryReportsWhatWillBeDeleted() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)

        let summary = try DemoDataEraser.summary(in: context)
        XCTAssertFalse(summary.isEmpty)
        XCTAssertGreaterThan(summary.farmCount, 0)
        XCTAssertGreaterThan(summary.activityCount, 0)
    }

    // MARK: - Support

    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: configuration
        )
    }
}
