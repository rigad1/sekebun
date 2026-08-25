import SwiftData
import XCTest
@testable import Sekebun

/// Contracts for the overhauled presentation layer.
///
/// These cover the parts of the redesign that carry meaning rather than styling:
/// how a number reads, how an outstanding decision is worded, and how records are
/// filed into the ledger folders.
final class LedgerPresentationTests: XCTestCase {

    // MARK: - Money and units

    func testMoneyDropsFalsePrecisionAndKeepsInformativeTenths() {
        XCTAssertEqual(SekebunFormatters.money(126_000_000), "Rp126M")
        XCTAssertEqual(SekebunFormatters.money(4_347_500), "Rp4.3M")
        XCTAssertEqual(SekebunFormatters.money(863_950_000), "Rp864M")
        XCTAssertEqual(SekebunFormatters.money(640_000), "Rp640k")
        XCTAssertEqual(SekebunFormatters.money(850), "Rp850")
        XCTAssertEqual(SekebunFormatters.money(0), "Rp0")
    }

    func testNegativeMoneyUsesATrueMinusSign() {
        XCTAssertEqual(SekebunFormatters.money(-4_300_000), "\u{2212}Rp4.3M")
    }

    func testExactMoneyStaysAvailableForRecordsAndVoiceOver() {
        XCTAssertEqual(SekebunFormatters.moneyExact(4_347_500), "Rp4,347,500")
    }

    func testWeightSwitchesToTonnesAtOneThousandKilograms() {
        XCTAssertEqual(SekebunFormatters.weight(kilograms: 1_840), "1.8 t")
        XCTAssertEqual(SekebunFormatters.weight(kilograms: 45_000), "45.0 t")
        XCTAssertEqual(SekebunFormatters.weight(kilograms: 940), "940 kg")
    }

    func testFreshnessReadsAsACompactAge() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(SekebunFormatters.freshness(from: now, relativeTo: now), "now")
        XCTAssertEqual(
            SekebunFormatters.freshness(from: now.addingTimeInterval(-3 * 3_600), relativeTo: now),
            "3h"
        )
        XCTAssertEqual(
            SekebunFormatters.freshness(from: now.addingTimeInterval(-5 * 86_400), relativeTo: now),
            "5d"
        )
        XCTAssertEqual(SekebunFormatters.freshness(from: nil, relativeTo: now), "No evidence")
    }

    // MARK: - Chrome text repair

    func testFixtureTagIsStrippedFromChromeButNotFromEmptyInput() {
        XCTAssertEqual(
            SekebunText.withoutFixtureTag("[DATA DEMO SINTETIS CP8] Penjualan TBS 45000 kg"),
            "Penjualan TBS 45000 kg"
        )
        XCTAssertEqual(SekebunText.withoutFixtureTag("Pemeriksaan daun"), "Pemeriksaan daun")
        XCTAssertNil(SekebunText.withoutFixtureTag(nil))
        XCTAssertNil(SekebunText.withoutFixtureTag("[ONLY A TAG]"))
    }

    @MainActor
    func testFarmDisplayNameDropsARepeatedLocalitySuffix() throws {
        let container = try makeContainer()
        let farm = Farm(name: "Kebun Keluarga — Demo Region", location: "Demo Region")
        container.mainContext.insert(farm)

        XCTAssertEqual(farm.displayName, "Kebun Keluarga")
        XCTAssertEqual(farm.initials, "KK")
    }

    @MainActor
    func testFarmDisplayNameKeepsANameThatIsNotADuplicate() throws {
        let container = try makeContainer()
        let farm = Farm(name: "Kebun Sawit Utara", location: "Riau")
        container.mainContext.insert(farm)

        XCTAssertEqual(farm.displayName, "Kebun Sawit Utara")
    }

    // MARK: - Attention wording

    @MainActor
    func testReceivableActionLeadsWithMoneyAndOffersAPaymentFollowUp() throws {
        let context = try makeContext()
        let (farm, crop) = makeFarmAndCrop(in: context)
        let sale = try confirmSale(
            in: context,
            farm: farm,
            crop: crop,
            total: 4_347_500,
            paymentState: .unpaid,
            date: SeedData.makeDate(year: 2026, month: 7, day: 17)
        )
        let asOf = SeedData.makeDate(year: 2026, month: 7, day: 20)

        let actions = AttentionPresentation.actions(
            items: RulesEngine.needsAttention(activities: [sale], crops: [crop], asOf: asOf),
            activities: [sale],
            asOf: asOf
        )

        let receivable = try XCTUnwrap(actions.first { $0.payment != nil })
        XCTAssertEqual(receivable.title, "Oil palm unpaid sale — Rp4.3M")
        XCTAssertEqual(receivable.rowTitle, "Oil palm unpaid")
        XCTAssertEqual(receivable.highlight, "Rp4.3M")
        XCTAssertTrue(receivable.isUrgent)
        XCTAssertEqual(receivable.payment?.amount, 4_347_500)
        XCTAssertFalse(receivable.title.localizedCaseInsensitiveContains("collect"))
        XCTAssertFalse(receivable.rowTitle.localizedCaseInsensitiveContains("collect"))
    }

    /// The headline and the dense row are different shapes of the same fact; a row
    /// that repeats the crop would wrap and cost the stack its density.
    @MainActor
    func testRowTitleIsShorterThanTheHeadlineAndMovesCropIntoContext() throws {
        let context = try makeContext()
        let (farm, crop) = makeFarmAndCrop(in: context)
        let sale = try confirmSale(
            in: context,
            farm: farm,
            crop: crop,
            total: 4_347_500,
            paymentState: .unpaid,
            date: SeedData.makeDate(year: 2026, month: 7, day: 17)
        )
        let asOf = SeedData.makeDate(year: 2026, month: 7, day: 20)

        let action = try XCTUnwrap(
            AttentionPresentation.actions(
                items: RulesEngine.needsAttention(activities: [sale], crops: [crop], asOf: asOf),
                activities: [sale],
                asOf: asOf
            ).first
        )

        XCTAssertLessThan(action.rowTitle.count, action.title.count)
        XCTAssertTrue(action.context.contains(crop.name))
    }

    @MainActor
    func testNextActionForACropIsTheOneTheFarmCardShows() throws {
        let context = try makeContext()
        let (farm, crop) = makeFarmAndCrop(in: context)
        let sale = try confirmSale(
            in: context,
            farm: farm,
            crop: crop,
            total: 1_000_000,
            paymentState: .unpaid,
            date: SeedData.makeDate(year: 2026, month: 7, day: 17)
        )
        let asOf = SeedData.makeDate(year: 2026, month: 7, day: 20)
        let actions = AttentionPresentation.actions(
            items: RulesEngine.needsAttention(activities: [sale], crops: [crop], asOf: asOf),
            activities: [sale],
            asOf: asOf
        )

        let next = AttentionPresentation.next(for: crop.id, in: actions)
        XCTAssertEqual(next?.id, actions.first?.id)
        XCTAssertNil(AttentionPresentation.next(for: UUID(), in: actions))
    }

    // MARK: - Ledger folders

    func testFolderMembershipCoversEveryRecordKindExactlyOnce() {
        let mapped = LedgerFolder.allCases.flatMap { Array($0.activityTypes) }
        XCTAssertEqual(Set(mapped).count, mapped.count, "an activity type may not sit in two folders")
        XCTAssertEqual(Set(mapped), Set(ActivityType.allCases), "every record kind needs a folder")
    }

    @MainActor
    func testFolderSummariesRollUpTheMonthByTheRightMeasure() throws {
        let context = try makeContext()
        let (farm, crop) = makeFarmAndCrop(in: context)
        let july = SeedData.makeDate(year: 2026, month: 7, day: 10)

        let sale = try confirmSale(
            in: context, farm: farm, crop: crop,
            total: 126_000_000, paymentState: .paid, date: july
        )
        let harvest = try confirmActivity(
            in: context, farm: farm, crop: crop, type: .harvest,
            quantity: 45_000, unit: "kg", total: nil, date: july
        )
        let cost = try confirmActivity(
            in: context, farm: farm, crop: crop, type: .buyInput,
            quantity: nil, unit: nil, total: 13_500_000, date: july
        )

        let summaries = LedgerFolderPresentation.summaries(
            activities: [sale, harvest, cost],
            filedDrafts: [],
            month: july,
            calendar: FarmAnalytics.localCalendar
        )

        func summary(_ folder: LedgerFolder) throws -> LedgerFolderSummary {
            try XCTUnwrap(summaries.first { $0.folder == folder })
        }

        XCTAssertEqual(try summary(.sales).detail, "Rp126M")
        XCTAssertEqual(try summary(.sales).count, 1)
        XCTAssertEqual(try summary(.harvests).detail, "45.0 t")
        XCTAssertEqual(try summary(.costs).detail, "Rp13.5M")
        XCTAssertTrue(try summary(.transfers).isEmpty)
    }

    /// Summarising the calendar's current month would report an empty farm to anyone
    /// opening the app before that month's first record.
    @MainActor
    func testSummaryMonthFallsBackToTheLatestMonthThatHasRecords() throws {
        let context = try makeContext()
        let (farm, crop) = makeFarmAndCrop(in: context)
        let july = SeedData.makeDate(year: 2026, month: 7, day: 10)
        let record = try confirmActivity(
            in: context, farm: farm, crop: crop, type: .harvest,
            quantity: 100, unit: "kg", total: nil, date: july
        )
        let calendar = FarmAnalytics.localCalendar

        let month = LedgerFolderPresentation.summaryMonth(
            activities: [record],
            asOf: SeedData.makeDate(year: 2026, month: 9, day: 3),
            calendar: calendar
        )

        XCTAssertTrue(calendar.isDate(month, equalTo: july, toGranularity: .month))
    }

    @MainActor
    func testEmptyLedgerStillReportsAMonthRatherThanNothing() throws {
        let asOf = SeedData.makeDate(year: 2026, month: 9, day: 3)
        let calendar = FarmAnalytics.localCalendar

        let month = LedgerFolderPresentation.summaryMonth(
            activities: [],
            asOf: asOf,
            calendar: calendar
        )

        XCTAssertTrue(calendar.isDate(month, equalTo: asOf, toGranularity: .month))
    }

    // MARK: - Support

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Farm.self, Crop.self, SourceEvidence.self, ExtractionDraft.self, Activity.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    /// Containers created for a test, held until it ends.
    ///
    /// `makeContainer().mainContext` returns a context whose container has no other
    /// owner, so ARC releases the container on the next line and every model fetched
    /// from that context becomes invalid. That takes the test host down mid-run rather
    /// than failing an assertion, which is why the crashes read as "unexpected exit"
    /// with no failing assertion attached.
    private var retainedContainers: [ModelContainer] = []

    override func tearDown() {
        retainedContainers.removeAll()
        super.tearDown()
    }

    @MainActor
    private func makeContext() throws -> ModelContext {
        let container = try makeContainer()
        retainedContainers.append(container)
        return container.mainContext
    }

    @MainActor
    private func makeFarmAndCrop(in context: ModelContext) -> (Farm, Crop) {
        let farm = Farm(name: "Kebun Uji", location: "Demo Region")
        let crop = Crop(
            farm: farm,
            name: "Oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Blok D"
        )
        context.insert(farm)
        context.insert(crop)
        return (farm, crop)
    }

    @MainActor
    private func confirmSale(
        in context: ModelContext,
        farm: Farm,
        crop: Crop,
        total: Int,
        paymentState: PaymentState,
        date: Date
    ) throws -> Activity {
        try confirmActivity(
            in: context, farm: farm, crop: crop, type: .sell,
            quantity: 1_850, unit: "kg", total: total, date: date, paymentState: paymentState
        )
    }

    @MainActor
    private func confirmActivity(
        in context: ModelContext,
        farm: Farm,
        crop: Crop,
        type: ActivityType,
        quantity: Double?,
        unit: String?,
        total: Int?,
        date: Date,
        paymentState: PaymentState? = nil
    ) throws -> Activity {
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "fixture",
            capturedAt: date,
            receivedAt: date,
            contentFingerprint: "\(type.rawValue)-\(date.timeIntervalSince1970)-\(total ?? 0)"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: type,
            proposedDate: date,
            proposedQuantity: quantity,
            proposedUnit: unit,
            proposedTotalValue: total,
            proposedPaymentState: paymentState,
            confidence: .high
        )
        context.insert(evidence)
        context.insert(draft)
        return try Activity.confirm(draft: draft, in: context)
    }
}
