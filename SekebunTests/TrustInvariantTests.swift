import SwiftData
import XCTest
@testable import Sekebun

@MainActor
final class TrustInvariantTests: XCTestCase {
    func testCP5DemoClockAndCascadeCopyStayLiveAndExact() {
        XCTAssertGreaterThanOrEqual(DemoClock.asOf, CP1Fixtures.asOfDate)

        let event = ConfirmationCascadeEvent(
            activityID: UUID(),
            draftID: UUID(),
            cropID: SeedData.palmID,
            cropName: "Oil palm",
            cropType: .sawit,
            amount: 2_900_000,
            month: CP1Fixtures.asOfDate
        )
        XCTAssertEqual(event.toastMessage, "Rp 2,900,000 added to July · Oil palm")
    }

    func testConfirmationCreatesExactlyOneActivity() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(
            farm: farm,
            name: "Oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Blok D"
        )
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Jual 1,2 ton TBS sawit",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: "test-confirmation"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: .sell,
            proposedDate: Date(timeIntervalSince1970: 1_700_000_000),
            proposedQuantity: 1_200,
            proposedUnit: "kg",
            proposedPricePerUnit: 2_400,
            proposedTotalValue: 2_880_000,
            confidence: .high,
            modelUsed: "test-model"
        )

        context.insert(farm)
        context.insert(crop)
        context.insert(evidence)
        context.insert(draft)
        try context.save()

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)

        let first = try Activity.confirm(draft: draft, in: context)
        let second = try Activity.confirm(draft: draft, in: context)

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 1)
        XCTAssertEqual(draft.status, .confirmed)
        XCTAssertEqual(first.totalValue, 2_880_000)
        XCTAssertEqual(first.draft?.id, draft.id)
        XCTAssertEqual(first.evidence?.id, evidence.id)
    }

    func testExtractionFailureStaysPendingAndCreatesNoActivity() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let evidence = SourceEvidence(
            kind: .screenshot,
            channel: .app,
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: "test-failure"
        )
        let draft = ExtractionDraft.manualFallback(
            evidence: evidence,
            failureMessage: "Network unavailable"
        )
        context.insert(evidence)
        context.insert(draft)
        try context.save()

        XCTAssertEqual(draft.status, .pending)
        XCTAssertEqual(draft.confidence, .manual)
        XCTAssertNil(draft.confirmedActivityID)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
    }

    func testSeedIsDeterministicAndComplete() throws {
        let container = try makeContainer()
        let context = container.mainContext

        try SeedData.seedIfEmpty(context)
        try SeedData.seedIfEmpty(context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Crop>()), 4)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SourceEvidence>()), 8)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExtractionDraft>()), 8)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 8)
    }

    func testCP1SeedIsIdempotentAndDrivesAttentionRules() throws {
        let container = try makeContainer()
        let context = container.mainContext

        try CP1Fixtures.seedIfNeeded(in: context)
        let activitiesAfterFirstSeed = try context.fetchCount(FetchDescriptor<Activity>())
        try CP1Fixtures.seedIfNeeded(in: context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Crop>()), 4)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), activitiesAfterFirstSeed)

        let attention = try CP1Fixtures.needsAttention(in: context)
        XCTAssertTrue(attention.contains { $0.reason == .receivable && $0.severity == .urgent })
        XCTAssertTrue(attention.contains { $0.reason == .lowConfidence })
        XCTAssertTrue(attention.contains {
            $0.reason == .fertilizerDue && $0.cropName == "Oil palm" && $0.title == "Fertilizer required for oil palm"
        })
        XCTAssertTrue(attention.contains {
            $0.reason == .pruningDue && $0.cropName == "Durian" && $0.title == "Pruning required for durian"
        })
        XCTAssertEqual(attention, attention.sorted {
            if $0.severity != $1.severity { return $0.severity > $1.severity }
            if $0.evidenceDate != $1.evidenceDate {
                return ($0.evidenceDate ?? .distantPast) > ($1.evidenceDate ?? .distantPast)
            }
            return $0.id < $1.id
        })

        let crops = try context.fetch(FetchDescriptor<Crop>())
        let palm = try XCTUnwrap(crops.first { $0.type == .sawit })
        let durian = try XCTUnwrap(crops.first { $0.type == .durian })
        let activities = try context.fetch(FetchDescriptor<Activity>())
        let palmYTD = FarmAnalytics.performance(
            for: palm.id,
            activities: activities,
            from: SeedData.makeDate(year: 2026, month: 1, day: 1),
            through: CP1Fixtures.asOfDate
        )
        XCTAssertEqual(palm.areaHa, 60)
        XCTAssertGreaterThan(palmYTD.revenue, 500_000_000)
        XCTAssertEqual(durian.currentStage, .growing)
        XCTAssertEqual(durian.treeCount, 320)
        XCTAssertFalse(activities.contains {
            $0.cropID == durian.id && [.harvest, .sell].contains($0.activityType)
        })
        XCTAssertGreaterThan(FarmAnalytics.performance(for: durian.id, activities: activities).costs, 0)
        let palmMonths = FarmAnalytics.monthlyPerformance(
            for: palm.id,
            activities: activities,
            through: CP1Fixtures.asOfDate,
            monthCount: 14
        )
        XCTAssertTrue(palmMonths.allSatisfy { $0.harvestedKilograms > 0 && $0.revenue > 0 })
        XCTAssertLessThan(palmMonths[3].harvestedKilograms, palmMonths[1].harvestedKilograms)
        let julyPalm = try XCTUnwrap(palmMonths.last)
        XCTAssertEqual(julyPalm.revenue, 45_000 * 2_800)
        XCTAssertEqual(julyPalm.costs, 45_000 * 300)
        XCTAssertEqual(julyPalm.net, 45_000 * 2_500)
        XCTAssertEqual(
            activities.filter { $0.cropID == palm.id && $0.activityType == .fertilize }.compactMap(\.totalValue).max(),
            60_000_000
        )
        XCTAssertTrue(activities.contains {
            $0.cropID == palm.id && $0.totalValue == 4_000_000 && ($0.notes ?? "").contains("Truk angkut rusak")
        })
    }

    func testCP4PendingReviewSeedIsExactlyThreeAndIdempotent() throws {
        let container = try makeContainer()
        let context = container.mainContext

        try CP1Fixtures.seedIfNeeded(in: context)
        let activitiesAfterFirstSeed = try context.fetchCount(FetchDescriptor<Activity>())
        try CP1Fixtures.seedIfNeeded(in: context)

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let seededPending = drafts.filter {
            $0.seedVersion == CP1Fixtures.pendingReviewSeedVersion
        }

        XCTAssertEqual(seededPending.count, CP1Fixtures.pendingReviewFixtureCount)
        XCTAssertEqual(seededPending.count, 3)
        XCTAssertTrue(seededPending.allSatisfy { $0.status == .pending })
        XCTAssertTrue(seededPending.allSatisfy { $0.proposedCropID == SeedData.palmID })
        XCTAssertEqual(Set(seededPending.map(\.evidenceID)).count, 3)
        let seededSale = try XCTUnwrap(seededPending.first { $0.proposedActivityType == .sell })
        XCTAssertEqual(seededSale.evidence?.rawText, "Jual 1,850 kg TBS @ Rp 2.350")
        XCTAssertTrue(seededSale.proposedNotes?.contains("payment pending") == true)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), activitiesAfterFirstSeed)
        XCTAssertFalse(try context.fetch(FetchDescriptor<Activity>()).contains {
            $0.seedVersion == CP1Fixtures.pendingReviewSeedVersion
        })
    }

    func testCP4ConfirmMovesOneSeededDraftAndCreatesExactlyOneActivity() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let saleDraft = try XCTUnwrap(drafts.first {
            $0.seedVersion == CP1Fixtures.pendingReviewSeedVersion &&
            $0.proposedActivityType == .sell
        })
        let activityCountBefore = try context.fetchCount(FetchDescriptor<Activity>())

        let first = try Activity.confirm(draft: saleDraft, in: context)
        let second = try Activity.confirm(draft: saleDraft, in: context)
        let seededDrafts = try context.fetch(FetchDescriptor<ExtractionDraft>()).filter {
            $0.seedVersion == CP1Fixtures.pendingReviewSeedVersion
        }

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), activityCountBefore + 1)
        XCTAssertEqual(seededDrafts.filter { $0.status == .pending }.count, 2)
        XCTAssertEqual(seededDrafts.filter { $0.status == .confirmed }.count, 1)
        XCTAssertEqual(saleDraft.status, .confirmed)
        XCTAssertEqual(saleDraft.confirmedActivityID, first.id)
        XCTAssertEqual(first.confirmedDraftID, saleDraft.id)
        XCTAssertEqual(first.evidenceID, saleDraft.evidenceID)
        XCTAssertEqual(first.totalValue, 4_347_500)

        let crops = try context.fetch(FetchDescriptor<Crop>())
        let activities = try context.fetch(FetchDescriptor<Activity>())
        let attention = RulesEngine.needsAttention(
            activities: activities,
            crops: crops,
            asOf: CP1Fixtures.asOfDate
        )
        XCTAssertTrue(attention.contains { $0.id == "receivable-\(first.id.uuidString)" })
    }

    func testLaterPaymentConfirmationClearsUnpaidSaleAttention() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crop = Crop(
            farm: farm,
            name: "Oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block D"
        )
        context.insert(farm)
        context.insert(crop)

        let saleDate = Date(timeIntervalSince1970: 1_700_000_000)
        let saleEvidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Sale recorded; payment pending.",
            capturedAt: saleDate,
            receivedAt: saleDate,
            contentFingerprint: "test-unpaid-sale"
        )
        let saleDraft = ExtractionDraft(
            evidence: saleEvidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: .sell,
            proposedDate: saleDate,
            proposedTotalValue: 4_347_500,
            proposedNotes: "Sale recorded; payment pending.",
            confidence: .high
        )
        context.insert(saleEvidence)
        context.insert(saleDraft)
        let sale = try Activity.confirm(draft: saleDraft, in: context)

        let beforePayment = RulesEngine.needsAttention(
            activities: [sale],
            crops: [crop],
            asOf: saleDate.addingTimeInterval(24 * 60 * 60)
        )
        XCTAssertTrue(beforePayment.contains { $0.reason == .receivable })

        let paymentDate = saleDate.addingTimeInterval(60 * 60)
        let paymentEvidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Payment received for the oil palm sale.",
            capturedAt: paymentDate,
            receivedAt: paymentDate,
            contentFingerprint: "test-sale-payment"
        )
        let paymentDraft = ExtractionDraft(
            evidence: paymentEvidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: .transferMoney,
            proposedDate: paymentDate,
            proposedTotalValue: 4_347_500,
            proposedNotes: "Payment received for the oil palm sale.",
            confidence: .high
        )
        context.insert(paymentEvidence)
        context.insert(paymentDraft)
        let payment = try Activity.confirm(draft: paymentDraft, in: context)

        let afterPayment = RulesEngine.needsAttention(
            activities: [sale, payment],
            crops: [crop],
            asOf: paymentDate
        )
        XCTAssertFalse(afterPayment.contains { $0.reason == .receivable })
    }

    func testDeterministicDemoExtractsBundledCoffeeSale() async throws {
        let farmID = UUID()
        let coffeeID = UUID()
        let destination = ExtractionDestination(
            farmID: farmID,
            farmName: "Kebun Keluarga",
            crops: [(coffeeID, "Arabica coffee", .kopi, "Blok C")]
        )
        let input = ExtractionInput(
            text: "Jual kopi green bean 198 kg, harga Rp73.000/kg. Pembayaran belum masuk.",
            imageData: Data([0x89, 0x50, 0x4E, 0x47]),
            imageMIMEType: "image/png",
            capturedAt: CP1Fixtures.asOfDate
        )

        let outcome = await ExtractionService.shared.extract(input, destination: destination)
        let proposal = try XCTUnwrap(outcome.proposals.first)

        XCTAssertEqual(proposal.farmID, farmID)
        XCTAssertEqual(proposal.cropID, coffeeID)
        XCTAssertEqual(proposal.activityType, .sell)
        XCTAssertEqual(proposal.quantity, 198)
        XCTAssertEqual(proposal.unit, "kg")
        XCTAssertEqual(proposal.pricePerUnit, 73_000)
        XCTAssertEqual(proposal.totalValue, 14_454_000)
    }

    func testCP3AnalyticsCoverTwelveMonthsWithInspectibleTotals() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)

        let activities = try context.fetch(FetchDescriptor<Activity>())
        let points = FarmAnalytics.monthlyCashflow(
            activities: activities,
            through: CP1Fixtures.asOfDate
        )

        XCTAssertEqual(points.count, 12)
        XCTAssertTrue(points.contains { $0.revenue > 0 })
        XCTAssertTrue(points.contains { $0.costs > 0 })
        XCTAssertEqual(points.map(\.net), points.map { $0.revenue - $0.costs })

        let palm = FarmAnalytics.monthlyPerformance(
            for: SeedData.palmID,
            activities: activities,
            through: CP1Fixtures.asOfDate
        )
        XCTAssertEqual(palm.count, 12)
        XCTAssertGreaterThan(palm.map(\.harvestedKilograms).reduce(0, +), 0)
    }

    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: Schema(SekebunSchemaV1.models),
            configurations: configuration
        )
    }
}
