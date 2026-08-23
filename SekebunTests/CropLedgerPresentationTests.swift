import SwiftData
import XCTest
@testable import Sekebun

/// Contracts for the crop screen's economics.
///
/// The crop detail screen used to compute these inline, which is how a literal
/// `60_000_000` fertilizer bill and a hand-typed "roughly 40 to 46 tonnes" summary
/// ended up inside a `View`. These tests pin the two properties that matter: every
/// figure traces to a confirmed record, and money that has moved is never blended with
/// money that is merely owed.
@MainActor
final class CropLedgerPresentationTests: XCTestCase {

    // MARK: - Commitments

    func testFertilizerCommitmentIsPricedFromTheLastConfirmedRoundNotALiteral() throws {
        let container = try seededContainer()
        let palm = try palmCrop(in: container)
        let activities = try activities(in: container)

        let commitment = try XCTUnwrap(
            CropLedgerPresentation.commitment(
                crop: palm,
                activities: activities,
                attention: try attention(in: container)
            )
        )

        let lastRecordedRound = activities
            .filter { $0.cropID == palm.id && $0.activityType == .fertilize }
            .filter { FarmAnalytics.costValue(for: $0) > 0 }
            .max { $0.date < $1.date }

        XCTAssertEqual(commitment.label, "Fertilizer round due")
        XCTAssertEqual(commitment.amount, FarmAnalytics.costValue(for: try XCTUnwrap(lastRecordedRound)))
        XCTAssertEqual(commitment.basisDate, lastRecordedRound?.date)
        XCTAssertTrue(commitment.isEstimated)
    }

    func testCommitmentWithNoComparableRoundCarriesNoAmount() throws {
        let container = try seededContainer()
        let palm = try palmCrop(in: container)
        let activitiesWithoutFertilizerHistory = try activities(in: container)
            .filter { $0.activityType != .fertilize }

        let commitment = CropLedgerPresentation.commitment(
            crop: palm,
            activities: activitiesWithoutFertilizerHistory,
            attention: try attention(in: container)
        )

        // The rules engine still says a round is due; the ledger simply cannot price it.
        // "Due, amount not recorded" is the honest reading, and it must not become zero.
        XCTAssertEqual(commitment?.label, "Fertilizer round due")
        XCTAssertNil(commitment?.amount)
        XCTAssertNil(commitment?.basisDate)
        XCTAssertEqual(commitment?.isEstimated, false)
    }

    // MARK: - Recorded versus committed

    func testCommitmentAttachesOnlyToTheCurrentMonth() throws {
        let container = try seededContainer()
        let ledgers = try palmLedgers(in: container)

        XCTAssertEqual(ledgers.count, 12)
        XCTAssertNotNil(ledgers.last?.commitment)
        XCTAssertTrue(ledgers.dropLast().allSatisfy { $0.commitment == nil })
    }

    func testRecordedNetExcludesTheCommitmentAndNetIncludesIt() throws {
        let container = try seededContainer()
        let latest = try XCTUnwrap(try palmLedgers(in: container).last)
        let owed = try XCTUnwrap(latest.commitment?.amount)

        XCTAssertEqual(latest.recordedNet, latest.revenue - latest.recordedCosts)
        XCTAssertEqual(latest.net, latest.recordedNet - owed)
        XCTAssertLessThan(latest.net, latest.recordedNet)
    }

    /// The chart's net line plots `recordedNet` for every month precisely so that a
    /// month carrying a commitment is never compared against months that carry none.
    func testEveryMonthReportsRecordedNetOnComparableTerms() throws {
        let container = try seededContainer()
        let ledgers = try palmLedgers(in: container)

        for ledger in ledgers {
            XCTAssertEqual(ledger.recordedNet, ledger.revenue - ledger.recordedCosts)
        }
    }

    func testUnitRatesAreNilRatherThanZeroWhenNothingWasHarvested() {
        let empty = CropMonthLedger(
            month: Date(timeIntervalSince1970: 1_800_000_000),
            harvestedKilograms: 0,
            revenue: 0,
            recordedCosts: 0,
            commitment: nil
        )

        XCTAssertNil(empty.costPerKilogram)
        XCTAssertNil(empty.pricePerKilogram)
        XCTAssertNil(empty.commitmentShare)
        XCTAssertFalse(empty.hasActivity)
    }

    // MARK: - Verdict

    func testVerdictLeadsWithPlainLanguageAndNamesTheCommitmentShare() throws {
        let container = try seededContainer()
        let latest = try XCTUnwrap(try palmLedgers(in: container).last)

        let verdict = CropLedgerPresentation.verdict(
            for: latest,
            subject: "Block D & E",
            asOf: CP1Fixtures.asOfDate
        )

        XCTAssertFalse(verdict.isAtRisk)
        XCTAssertTrue(verdict.headline.hasSuffix("is paying."), verdict.headline)
        XCTAssertEqual(
            verdict.detail?.contains("fertilizer round due"),
            true,
            String(describing: verdict.detail)
        )
    }

    func testAMonthThatDoesNotCoverItsCostsIsMarkedAtRisk() {
        let month = Date(timeIntervalSince1970: 1_800_000_000)
        let losing = CropMonthLedger(
            month: month,
            harvestedKilograms: 1_000,
            revenue: 5_000_000,
            recordedCosts: 9_000_000,
            commitment: nil
        )

        let verdict = CropLedgerPresentation.verdict(for: losing, subject: "Block D", asOf: month)

        XCTAssertTrue(verdict.isAtRisk)
        XCTAssertTrue(verdict.headline.hasSuffix("does not cover its costs."), verdict.headline)
    }

    func testSpendWithoutASaleIsMarkedAtRisk() {
        let month = Date(timeIntervalSince1970: 1_800_000_000)
        let spendOnly = CropMonthLedger(
            month: month,
            harvestedKilograms: 0,
            revenue: 0,
            recordedCosts: 4_000_000,
            commitment: nil
        )

        let verdict = CropLedgerPresentation.verdict(for: spendOnly, subject: "Block D", asOf: month)

        XCTAssertTrue(verdict.isAtRisk)
        XCTAssertTrue(verdict.headline.hasSuffix("is all spend so far."), verdict.headline)
    }

    func testAnEmptyMonthInvitesCaptureRatherThanReportingZero() {
        let month = Date(timeIntervalSince1970: 1_800_000_000)
        let empty = CropMonthLedger(
            month: month,
            harvestedKilograms: 0,
            revenue: 0,
            recordedCosts: 0,
            commitment: nil
        )

        let verdict = CropLedgerPresentation.verdict(for: empty, subject: "Block D", asOf: month)

        XCTAssertFalse(verdict.isAtRisk)
        XCTAssertTrue(verdict.headline.contains("Nothing recorded"), verdict.headline)
    }

    // MARK: - Harvest cadence

    func testHarvestCadenceIsBuiltFromConfirmedRoundsNotTheCalendar() throws {
        let container = try seededContainer()
        let palm = try palmCrop(in: container)
        let activities = try activities(in: container)

        let cadence = CropLedgerPresentation.harvestCadence(
            crop: palm,
            activities: activities,
            asOf: CP1Fixtures.asOfDate
        )

        let recordedHarvests = activities.filter {
            $0.cropID == palm.id
                && $0.activityType == .harvest
                && $0.date <= CP1Fixtures.asOfDate
                && FarmAnalytics.harvestedKilograms(for: $0) > 0
        }

        XCTAssertFalse(cadence.rounds.isEmpty)
        XCTAssertEqual(cadence.rounds.count, min(recordedHarvests.count, 12))
        XCTAssertTrue(cadence.rounds.allSatisfy { $0.kilograms > 0 })
        // Oldest first, so the strip reads left to right as time.
        XCTAssertEqual(cadence.rounds.map(\.date), cadence.rounds.map(\.date).sorted())
        XCTAssertNil(cadence.rounds.first?.gapDays)
    }

    func testCadenceReportsNoTypicalGapUntilTwoRoundsExist() {
        let single = HarvestCadence(
            rounds: [
                HarvestRound(date: Date(timeIntervalSince1970: 1_800_000_000), kilograms: 900, gapDays: nil)
            ],
            typicalGapDays: nil,
            daysSinceLastRound: 3
        )

        XCTAssertNil(single.typicalGapDays)
        XCTAssertFalse(single.isOverdue)
    }

    func testARoundIsLateOnlyWhenItRunsWellPastTheUsualGap() {
        func cadence(daysSince: Int) -> HarvestCadence {
            HarvestCadence(
                rounds: [
                    HarvestRound(date: Date(timeIntervalSince1970: 1_799_000_000), kilograms: 900, gapDays: nil),
                    HarvestRound(date: Date(timeIntervalSince1970: 1_800_000_000), kilograms: 950, gapDays: 12)
                ],
                typicalGapDays: 12,
                daysSinceLastRound: daysSince
            )
        }

        XCTAssertFalse(cadence(daysSince: 12).isOverdue)
        XCTAssertFalse(cadence(daysSince: 18).isOverdue)
        XCTAssertTrue(cadence(daysSince: 19).isOverdue)
    }

    // MARK: - Season shading

    func testRainySpansMergeContiguousMonthsAndMoveWithTheCalendar() throws {
        let calendar = FarmAnalytics.localCalendar
        let months = (0..<12).compactMap {
            calendar.date(from: DateComponents(year: 2025, month: 1 + $0, day: 1))
        }

        let spans = SawitSeason.rainySpans(across: months, calendar: calendar)

        // September through December is one unbroken span, not four rectangles.
        XCTAssertEqual(spans.count, 1)
        let span = try XCTUnwrap(spans.first)
        XCTAssertEqual(calendar.component(.month, from: span.start), 9)
        XCTAssertEqual(calendar.component(.month, from: span.end), 1)
        XCTAssertEqual(calendar.component(.year, from: span.end), 2026)
    }

    // MARK: - Support

    /// The container must outlive the context. Returning only `container.mainContext`
    /// lets the container deallocate, which invalidates every fetched model and takes
    /// the test host down with it rather than failing an assertion.
    private func seededContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: configuration
        )
        try CP1Fixtures.seedIfNeeded(in: container.mainContext)
        return container
    }

    private func palmCrop(in container: ModelContainer) throws -> Crop {
        let crops = try container.mainContext.fetch(FetchDescriptor<Crop>())
        return try XCTUnwrap(crops.first { $0.type == .sawit })
    }

    private func activities(in container: ModelContainer) throws -> [Activity] {
        try container.mainContext.fetch(FetchDescriptor<Activity>())
    }

    private func attention(in container: ModelContainer) throws -> [AttentionItem] {
        RulesEngine.needsAttention(
            activities: try activities(in: container),
            crops: try container.mainContext.fetch(FetchDescriptor<Crop>()),
            asOf: CP1Fixtures.asOfDate
        )
    }

    private func palmLedgers(in container: ModelContainer) throws -> [CropMonthLedger] {
        CropLedgerPresentation.monthLedgers(
            crop: try palmCrop(in: container),
            activities: try activities(in: container),
            attention: try attention(in: container),
            asOf: CP1Fixtures.asOfDate
        )
    }
}
