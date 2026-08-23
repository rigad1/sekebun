import CryptoKit
import SwiftData
import XCTest
@testable import Sekebun

@MainActor
final class TrustInvariantTests: XCTestCase {
    func testPalmSalePaymentStatePersistsThroughConfirmationAndUsesFullEquation() throws {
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
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Jual 1,850 kg TBS @ Rp 2.350. Pembayaran belum masuk.",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: "test-payment-state"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: .sell,
            proposedDate: Date(timeIntervalSince1970: 1_700_000_000),
            proposedQuantity: 1_850,
            proposedUnit: "kg",
            proposedPricePerUnit: 2_350,
            proposedTotalValue: 4_347_500,
            proposedPaymentState: .unpaid,
            confidence: .high
        )

        context.insert(farm)
        context.insert(crop)
        context.insert(evidence)
        context.insert(draft)

        let activity = try Activity.confirm(draft: draft, in: context)

        XCTAssertEqual(activity.paymentState, .unpaid)
        XCTAssertEqual(
            EvidenceReviewPresentation.saleEquation(
                quantity: activity.quantity,
                unit: activity.unit,
                pricePerUnit: activity.pricePerUnit,
                totalValue: activity.totalValue,
                paymentState: activity.paymentState
            ),
            "1,850 kg × Rp2,350/kg = Rp4,347,500 · Unpaid"
        )
    }

    func testSalePaymentLabelDistinguishesPartialPaidAndUnrecordedStates() {
        XCTAssertEqual(EvidenceReviewPresentation.paymentLabel(for: .partiallyPaid), "Partially paid")
        XCTAssertEqual(EvidenceReviewPresentation.paymentLabel(for: .paid), "Paid")
        XCTAssertEqual(EvidenceReviewPresentation.paymentLabel(for: nil), "Payment not recorded")
    }

    func testSaleWithoutNewPaymentFieldRemainsReadableAfterConfirmation() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Legacy farm", location: "Demo Region")
        let crop = Crop(
            farm: farm,
            name: "Oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block D"
        )
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Jual 1,850 kg TBS @ Rp 2.350",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: "legacy-sale-without-payment"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: .sell,
            proposedDate: evidence.capturedAt,
            proposedQuantity: 1_850,
            proposedUnit: "kg",
            proposedPricePerUnit: 2_350,
            proposedTotalValue: 4_347_500,
            confidence: .high
        )
        context.insert(farm)
        context.insert(crop)
        context.insert(evidence)
        context.insert(draft)

        let activity = try Activity.confirm(draft: draft, in: context)

        XCTAssertNil(activity.paymentState)
        XCTAssertEqual(
            EvidenceReviewPresentation.saleEquation(
                quantity: activity.quantity,
                unit: activity.unit,
                pricePerUnit: activity.pricePerUnit,
                totalValue: activity.totalValue,
                paymentState: activity.paymentState
            ),
            "1,850 kg × Rp2,350/kg = Rp4,347,500 · Payment not recorded"
        )
    }

    func testInboxTitleUsesTheActualCropAndRecordKind() {
        XCTAssertEqual(
            EvidenceReviewPresentation.inboxTitle(
                for: .sell,
                cropName: "Durian",
                evidenceKind: .text,
                failureMessage: nil
            ),
            "Durian sale"
        )
        XCTAssertEqual(
            EvidenceReviewPresentation.inboxTitle(
                for: .harvest,
                cropName: "Oil palm",
                evidenceKind: .image,
                failureMessage: nil
            ),
            "Oil palm harvest report"
        )
    }

    func testInboxSectionMembershipDerivesOnlyFromPersistedDraftStatus() {
        XCTAssertEqual(InboxPresentationPolicy.section(for: .pending), .pending)
        XCTAssertEqual(InboxPresentationPolicy.section(for: .confirmed), .confirmed)
        XCTAssertEqual(InboxPresentationPolicy.section(for: .failed), .attention)
        XCTAssertEqual(InboxPresentationPolicy.section(for: .duplicate), .duplicate)
        XCTAssertEqual(InboxPresentationPolicy.section(for: .filed), .filed)
        XCTAssertNil(InboxPresentationPolicy.section(for: .discarded))

        XCTAssertEqual(InboxPresentationPolicy.presentationGroup(for: .pending), .decision)
        XCTAssertEqual(InboxPresentationPolicy.presentationGroup(for: .failed), .decision)
        XCTAssertEqual(InboxPresentationPolicy.presentationGroup(for: .duplicate), .exception)
        XCTAssertEqual(InboxPresentationPolicy.presentationGroup(for: .confirmed), .resolved)
        XCTAssertEqual(InboxPresentationPolicy.presentationGroup(for: .filed), .resolved)
        XCTAssertNil(InboxPresentationPolicy.presentationGroup(for: .discarded))
    }

    func testInboxConfirmationPresentationRequiresMatchingFarmOriginAndVisibleStableID() {
        let farmID = UUID(uuidString: "90000000-0000-0000-0000-000000000001")!
        let draftID = UUID(uuidString: "90000000-0000-0000-0000-000000000002")!
        let otherDraftID = UUID(uuidString: "90000000-0000-0000-0000-000000000003")!
        let inboxEvent = ConfirmationCascadeEvent(
            activityID: UUID(),
            draftID: draftID,
            farmID: farmID,
            farmName: "Kebun Sejahtera",
            cropID: SeedData.palmID,
            cropName: "Oil palm",
            cropType: .sawit,
            activityType: .sell,
            amount: 2_900_000,
            month: CP1Fixtures.asOfDate,
            origin: .inbox
        )
        let captureEvent = ConfirmationCascadeEvent(
            activityID: inboxEvent.activityID,
            draftID: inboxEvent.draftID,
            farmID: inboxEvent.farmID,
            farmName: inboxEvent.farmName,
            cropID: inboxEvent.cropID,
            cropName: inboxEvent.cropName,
            cropType: inboxEvent.cropType,
            activityType: inboxEvent.activityType,
            amount: inboxEvent.amount,
            month: inboxEvent.month,
            origin: .capture
        )

        XCTAssertEqual(
            InboxPresentationPolicy.targetDraftID(
                for: inboxEvent,
                activeFarmID: farmID,
                visibleConfirmedDraftIDs: [draftID, otherDraftID]
            ),
            draftID
        )
        XCTAssertNil(
            InboxPresentationPolicy.targetDraftID(
                for: inboxEvent,
                activeFarmID: UUID(),
                visibleConfirmedDraftIDs: [draftID]
            )
        )
        XCTAssertNil(
            InboxPresentationPolicy.targetDraftID(
                for: captureEvent,
                activeFarmID: farmID,
                visibleConfirmedDraftIDs: [draftID]
            )
        )
        XCTAssertNil(
            InboxPresentationPolicy.targetDraftID(
                for: inboxEvent,
                activeFarmID: farmID,
                visibleConfirmedDraftIDs: [otherDraftID]
            )
        )
    }

    func testCaptureExtractionFastPathNeverRevealsProcessing() async {
        var revealCount = 0
        let resolution = await CaptureExtractionCoordinator.resolve(
            input: testExtractionInput,
            destination: testExtractionDestination,
            noticeableWait: .milliseconds(100),
            timeout: .seconds(1),
            extractor: { _, _ in self.testExtractionOutcome }
        ) {
            revealCount += 1
        }

        guard case .outcome(let outcome) = resolution else {
            return XCTFail("Fast extraction should return its real outcome.")
        }
        XCTAssertEqual(outcome.model, "test-extractor")
        XCTAssertEqual(revealCount, 0)
    }

    func testCaptureExtractionSlowPathRevealsOneTruthfulStatus() async {
        var revealCount = 0
        let resolution = await CaptureExtractionCoordinator.resolve(
            input: testExtractionInput,
            destination: testExtractionDestination,
            noticeableWait: .milliseconds(5),
            timeout: .seconds(1),
            extractor: { _, _ in
                try? await Task.sleep(for: .milliseconds(30))
                return self.testExtractionOutcome
            }
        ) {
            revealCount += 1
        }

        guard case .outcome = resolution else {
            return XCTFail("Slow extraction should return its real outcome.")
        }
        XCTAssertEqual(revealCount, 1)
    }

    func testCaptureExtractionTimeoutCancelsWorkAndReturnsFallbackResolution() async {
        var revealCount = 0
        let resolution = await CaptureExtractionCoordinator.resolve(
            input: testExtractionInput,
            destination: testExtractionDestination,
            noticeableWait: .milliseconds(5),
            timeout: .milliseconds(20),
            extractor: { _, _ in
                try? await Task.sleep(for: .seconds(5))
                return self.testExtractionOutcome
            }
        ) {
            revealCount += 1
        }

        guard case .timedOut = resolution else {
            return XCTFail("Stalled extraction should resolve to a manual fallback timeout.")
        }
        XCTAssertEqual(revealCount, 1)
    }

    func testCP5DemoClockAndCascadeCopyStayLiveAndExact() {
        XCTAssertGreaterThanOrEqual(DemoClock.asOf, CP1Fixtures.asOfDate)

        let farmID = UUID(uuidString: "90000000-0000-0000-0000-000000000001")!
        let otherFarmID = UUID(uuidString: "90000000-0000-0000-0000-000000000002")!
        let event = ConfirmationCascadeEvent(
            activityID: UUID(),
            draftID: UUID(),
            farmID: farmID,
            farmName: "Kebun Sejahtera",
            cropID: SeedData.palmID,
            cropName: "Oil palm",
            cropType: .sawit,
            activityType: .sell,
            amount: 2_900_000,
            month: CP1Fixtures.asOfDate,
            origin: .capture
        )
        XCTAssertEqual(
            event.receiptMessage,
            "Sale saved to Oil palm at Kebun Sejahtera. · Rp 2,900,000"
        )
        XCTAssertTrue(event.belongs(to: farmID))
        XCTAssertFalse(event.belongs(to: otherFarmID))
        XCTAssertFalse(event.belongs(to: nil))
    }

    func testConfirmationReceiptsNameEveryOutcomeAndExactDestination() {
        let farmID = UUID()
        let cases: [(ActivityType, String)] = [
            (.sell, "Sale"),
            (.fertilize, "Fertilizing"),
            (.harvest, "Harvest"),
            (.spray, "Spraying"),
            (.trim, "Trimming"),
            (.buyInput, "Input purchase"),
            (.transferMoney, "Money transfer"),
            (.observation, "Observation")
        ]

        for (activityType, outcome) in cases {
            let event = ConfirmationCascadeEvent(
                activityID: UUID(),
                draftID: UUID(),
                farmID: farmID,
                farmName: "Kebun Sejahtera",
                cropID: SeedData.durianID,
                cropName: "Durian Musang King",
                cropType: .durian,
                activityType: activityType,
                amount: activityType == .sell ? 750_000 : nil,
                month: CP1Fixtures.asOfDate,
                origin: .inbox
            )
            let amount = activityType == .sell ? " · Rp 750,000" : ""
            XCTAssertEqual(
                event.receiptMessage,
                "\(outcome) saved to Durian Musang King at Kebun Sejahtera.\(amount)"
            )
        }
    }

    func testFarmWideReceiptStillNamesItsFarmDestination() {
        let event = ConfirmationCascadeEvent(
            activityID: UUID(),
            draftID: UUID(),
            farmID: UUID(),
            farmName: "Kebun Sejahtera",
            cropID: nil,
            cropName: "Farm-wide",
            cropType: nil,
            activityType: .transferMoney,
            amount: nil,
            month: CP1Fixtures.asOfDate,
            origin: .capture
        )

        XCTAssertEqual(
            event.receiptMessage,
            "Money transfer saved to Kebun Sejahtera (farm-wide)."
        )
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

    func testConfirmationRejectsCropFromDifferentFarm() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let selectedFarm = Farm(name: "Selected farm", location: "Demo Region")
        let otherFarm = Farm(name: "Other farm", location: "Demo Region")
        let otherFarmCrop = Crop(
            farm: otherFarm,
            name: "Other oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block Z"
        )
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Harvested oil palm in Block Z",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: "test-cross-farm-rejection"
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: selectedFarm.id,
            proposedCropID: otherFarmCrop.id,
            proposedActivityType: .harvest,
            proposedDate: Date(timeIntervalSince1970: 1_700_000_000),
            proposedQuantity: 1_000,
            proposedUnit: "kg",
            confidence: .high
        )

        context.insert(selectedFarm)
        context.insert(otherFarm)
        context.insert(otherFarmCrop)
        context.insert(evidence)
        context.insert(draft)
        try context.save()

        XCTAssertThrowsError(try Activity.confirm(draft: draft, in: context)) { error in
            XCTAssertEqual(error as? ConfirmationError, .destinationMismatch("crop"))
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
        XCTAssertEqual(draft.status, .pending)
        XCTAssertNil(draft.confirmedActivityID)
    }

    func testExtractionFailureIsRetryableAndCreatesNoActivity() throws {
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

        XCTAssertEqual(draft.status, .failed)
        XCTAssertEqual(draft.confidence, .manual)
        XCTAssertNil(draft.confirmedActivityID)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
    }

    func testFileOnlyIsIdempotentAndKeepsSourceWithoutActivity() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let evidence = SourceEvidence(
            kind: .text, channel: .app, rawText: "Keep this note",
            capturedAt: .now, receivedAt: .now, contentFingerprint: "file-only"
        )
        let draft = ExtractionDraft(evidence: evidence, confidence: .manual)
        context.insert(evidence)
        context.insert(draft)
        try context.save()

        try ExtractionDraft.fileOnly(draft: draft, in: context)
        try ExtractionDraft.fileOnly(draft: draft, in: context)

        XCTAssertEqual(draft.status, .filed)
        XCTAssertNotNil(draft.filedAt)
        XCTAssertNotNil(draft.evidence)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
    }

    func testProposalProvenanceSurvivesOwnerEdits() {
        let evidence = SourceEvidence(
            kind: .text, channel: .app, rawText: "Harvested 900 kg",
            capturedAt: .now, receivedAt: .now, contentFingerprint: "provenance"
        )
        let draft = ExtractionDraft(evidence: evidence, confidence: .manual)
        let outcome = ExtractionOutcome(proposals: [testExtractionOutcome.proposals[0]], mode: .deterministicDemo, model: "test-model")
        draft.recordProposal(testExtractionOutcome.proposals[0], outcome: outcome)
        draft.proposedQuantity = 800
        draft.wasEditedByUser = true

        XCTAssertEqual(draft.proposalHistory.count, 1)
        XCTAssertEqual(draft.proposalHistory[0].values.quantity, 900)
        XCTAssertEqual(draft.proposalHistory[0].observedFields, ["quantity", "unit"])
    }

    func testSeedIsDeterministicAndComplete() throws {
        let container = try makeContainer()
        let context = container.mainContext

        try SeedData.seedIfEmpty(context)
        try SeedData.seedIfEmpty(context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 1)
        let crops = try context.fetch(FetchDescriptor<Crop>())
            .sorted { $0.type.presentationOrder < $1.type.presentationOrder }
        XCTAssertEqual(crops.map(\.type), CropType.supportedBetaCases)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SourceEvidence>()), 4)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExtractionDraft>()), 4)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 4)
    }

    func testCP1SeedIsIdempotentAndDrivesAttentionRules() throws {
        let container = try makeContainer()
        let context = container.mainContext

        try CP1Fixtures.seedIfNeeded(in: context)
        let activitiesAfterFirstSeed = try context.fetchCount(FetchDescriptor<Activity>())
        try CP1Fixtures.seedIfNeeded(in: context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Farm>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Crop>()), 2)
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
        XCTAssertEqual(Set(seededPending.compactMap(\.proposedCropID)), [SeedData.palmID, SeedData.durianID])
        XCTAssertEqual(Set(seededPending.map(\.evidenceID)).count, 3)
        let seededSale = try XCTUnwrap(seededPending.first { $0.proposedActivityType == .sell })
        XCTAssertEqual(seededSale.evidence?.rawText, "Jual 1,850 kg TBS @ Rp 2.350")
        XCTAssertTrue(seededSale.proposedNotes?.contains("payment pending") == true)
        let durianObservation = try XCTUnwrap(seededPending.first {
            $0.proposedCropID == SeedData.durianID && $0.proposedActivityType == .observation
        })
        XCTAssertEqual(durianObservation.evidence?.kind, .image)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), activitiesAfterFirstSeed)
        XCTAssertFalse(try context.fetch(FetchDescriptor<Activity>()).contains {
            $0.seedVersion == CP1Fixtures.pendingReviewSeedVersion
        })
    }

    func testCP4UpgradeReplacesOnlyUntouchedLegacySyntheticReceipt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        _ = try insertLegacyPendingInputFixture(in: context)

        try CP1Fixtures.seedIfNeeded(in: context)

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let evidence = try context.fetch(FetchDescriptor<SourceEvidence>())
        XCTAssertFalse(drafts.contains { $0.id == legacyPendingDraftID })
        XCTAssertFalse(evidence.contains { $0.id == legacyPendingEvidenceID })

        let replacement = try XCTUnwrap(drafts.first { $0.id == durianObservationDraftID })
        XCTAssertEqual(replacement.seedVersion, CP1Fixtures.pendingReviewSeedVersion)
        XCTAssertEqual(replacement.proposedCropID, SeedData.durianID)
        XCTAssertEqual(replacement.proposedActivityType, .observation)
        XCTAssertEqual(replacement.status, .pending)
    }

    func testCP4UpgradePreservesEditedLegacySyntheticReceipt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        _ = try insertLegacyPendingInputFixture(in: context, wasEditedByUser: true)

        try CP1Fixtures.seedIfNeeded(in: context)

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let preserved = try XCTUnwrap(drafts.first { $0.id == legacyPendingDraftID })
        XCTAssertTrue(preserved.wasEditedByUser)
        XCTAssertEqual(preserved.evidence?.rawText, legacyPendingReceiptText)
        XCTAssertFalse(drafts.contains { $0.id == durianObservationDraftID })
    }

    func testCP4UpgradePreservesConfirmedLegacySyntheticReceipt() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let legacyDraft = try insertLegacyPendingInputFixture(in: context)
        let legacyActivity = try Activity.confirm(draft: legacyDraft, in: context)

        try CP1Fixtures.seedIfNeeded(in: context)

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let activities = try context.fetch(FetchDescriptor<Activity>())
        let preserved = try XCTUnwrap(drafts.first { $0.id == legacyPendingDraftID })
        XCTAssertEqual(preserved.status, .confirmed)
        XCTAssertEqual(preserved.confirmedActivityID, legacyActivity.id)
        XCTAssertTrue(activities.contains { $0.id == legacyActivity.id })
        XCTAssertFalse(drafts.contains { $0.id == durianObservationDraftID })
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

    func testDeterministicDemoExtractsPalmSaleAndDurianObservation() async throws {
        let farmID = UUID()
        let palmID = UUID()
        let durianID = UUID()
        let destination = ExtractionDestination(
            farmID: farmID,
            farmName: "Kebun Keluarga",
            crops: [
                (palmID, "Oil palm", .sawit, "Block D & E"),
                (durianID, "Durian", .durian, "Block A & B")
            ]
        )
        let saleInput = ExtractionInput(
            text: "Jual 1,850 kg TBS @ Rp 2.350. Pembayaran belum masuk.",
            imageData: nil,
            imageMIMEType: "image/png",
            capturedAt: CP1Fixtures.asOfDate
        )

        let saleOutcome = await ExtractionService.shared.extract(saleInput, destination: destination)
        let sale = try XCTUnwrap(saleOutcome.proposals.first)

        XCTAssertEqual(sale.farmID, farmID)
        XCTAssertEqual(sale.cropID, palmID)
        XCTAssertEqual(sale.activityType, .sell)
        XCTAssertEqual(sale.quantity, 1_850)
        XCTAssertEqual(sale.unit, "kg")
        XCTAssertEqual(sale.pricePerUnit, 2_350)
        XCTAssertEqual(sale.totalValue, 4_347_500)

        let observationInput = ExtractionInput(
            text: "Foto durian Blok B: beberapa daun ada bercak setelah hujan.",
            imageData: Data([0x89, 0x50, 0x4E, 0x47]),
            imageMIMEType: "image/png",
            capturedAt: CP1Fixtures.asOfDate
        )
        let observationOutcome = await ExtractionService.shared.extract(observationInput, destination: destination)
        let observation = try XCTUnwrap(observationOutcome.proposals.first)
        XCTAssertEqual(observation.farmID, farmID)
        XCTAssertEqual(observation.cropID, durianID)
        XCTAssertEqual(observation.activityType, .observation)
        XCTAssertNil(observation.quantity)
        XCTAssertNil(observation.pricePerUnit)
        XCTAssertNil(observation.totalValue)
    }

    func testSupportedBetaCropScopeExcludesLegacyAndPreservesPalmFirst() throws {
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let crops = [
            Crop(farm: farm, name: "Rice", type: .padi, currentStage: .growing, blockLabel: "Block R"),
            Crop(farm: farm, name: "Durian", type: .durian, currentStage: .flowering, blockLabel: "Block B"),
            Crop(farm: farm, name: "Coffee", type: .kopi, currentStage: .harvest, blockLabel: "Block C"),
            Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Block A")
        ]

        let scoped = FarmRouting.crops(activeFarmID: farm.id, from: crops)
        XCTAssertEqual(scoped.map(\.type), CropType.supportedBetaCases)
        XCTAssertEqual(
            try XCTUnwrap(FarmRouting.destination(activeFarmID: farm.id, farms: [farm], crops: crops))
                .crops.map(\.type),
            CropType.supportedBetaCases
        )
    }

    func testLegacyCoffeeAndRicePersistedValuesReopenAndDecode() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("store")
        defer { try? FileManager.default.removeItem(at: storeURL) }

        do {
            let container = try ModelContainer(
                for: Schema(SekebunSchemaV1.models),
                configurations: ModelConfiguration(url: storeURL)
            )
            let context = container.mainContext
            let farm = Farm(name: "Legacy farm", location: "Demo Region")
            context.insert(farm)
            context.insert(Crop(farm: farm, name: "Coffee", type: .kopi, currentStage: .harvest, blockLabel: "Block C"))
            context.insert(Crop(farm: farm, name: "Rice", type: .padi, currentStage: .growing, blockLabel: "Block R"))
            try context.save()
        }

        let reopened = try ModelContainer(
            for: Schema(SekebunSchemaV1.models),
            configurations: ModelConfiguration(url: storeURL)
        )
        let legacyTypes = Set(try reopened.mainContext.fetch(FetchDescriptor<Crop>()).map(\.type))
        XCTAssertEqual(legacyTypes, [.kopi, .padi])
        XCTAssertTrue(legacyTypes.allSatisfy { !$0.isSupportedInBeta })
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

    func testMonthlyReviewUsesConfirmedScopedRecordsAndDeterministicCashflow() throws {
        let container = try makeContainer()
        let context = container.mainContext
        try CP1Fixtures.seedIfNeeded(in: context)

        let crops = try context.fetch(FetchDescriptor<Crop>())
        let activities = try context.fetch(FetchDescriptor<Activity>())
        let scopedCrops = crops.filter { $0.farmID == SeedData.farmID && $0.type.isSupportedInBeta }
        let scopedActivities = activities.filter { $0.farmID == SeedData.farmID }
        let review = FarmAnalytics.monthlyReview(
            farmID: SeedData.farmID,
            activities: activities,
            crops: scopedCrops,
            month: CP1Fixtures.asOfDate,
            generatedAt: CP1Fixtures.asOfDate
        )
        let calendar = FarmAnalytics.localCalendar
        let monthActivities = scopedActivities.filter {
            calendar.isDate($0.date, equalTo: CP1Fixtures.asOfDate, toGranularity: .month)
        }

        XCTAssertEqual(review.confirmedRecordCount, monthActivities.count)
        XCTAssertEqual(review.revenue, monthActivities.reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) })
        XCTAssertEqual(review.costs, monthActivities.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) })
        XCTAssertEqual(review.evidenceSourceCount, Set(monthActivities.map(\.evidenceID)).count)
        XCTAssertEqual(
            review.unpaidReceivables,
            RulesEngine.outstandingReceivableActivities(
                activities: scopedActivities,
                crops: scopedCrops,
                asOf: CP1Fixtures.asOfDate
            ).reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) }
        )
    }

    func testActiveFarmDestinationUsesExactFarmAndOnlyItsCrops() throws {
        let selectedFarm = Farm(name: "Selected farm", location: "Demo Region")
        let otherFarm = Farm(name: "Other farm", location: "Demo Region")
        let selectedCrop = Crop(
            farm: selectedFarm,
            name: "Selected oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block A"
        )
        let otherCrop = Crop(
            farm: otherFarm,
            name: "Other oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block B"
        )
        let destination = try XCTUnwrap(
            FarmRouting.destination(
                activeFarmID: selectedFarm.id,
                farms: [otherFarm, selectedFarm],
                crops: [otherCrop, selectedCrop]
            )
        )

        XCTAssertEqual(destination.farmID, selectedFarm.id)
        XCTAssertEqual(destination.crops.map(\.id), [selectedCrop.id])
        XCTAssertNil(
            FarmRouting.destination(
                activeFarmID: nil,
                farms: [selectedFarm, otherFarm],
                crops: [selectedCrop, otherCrop]
            )
        )
    }

    func testUnassignedReviewRequiresExplicitFarmBeforeOfferingItsCrops() {
        let selectedFarm = Farm(name: "Selected farm", location: "Demo Region")
        let otherFarm = Farm(name: "Other farm", location: "Demo Region")
        let selectedCrop = Crop(
            farm: selectedFarm,
            name: "Selected oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block A"
        )
        let otherCrop = Crop(
            farm: otherFarm,
            name: "Other durian",
            type: .durian,
            currentStage: .flowering,
            blockLabel: "Block B"
        )
        let farms = [selectedFarm, otherFarm]
        let crops = [selectedCrop, otherCrop]

        XCTAssertEqual(
            FarmRouting.reviewFarmChoices(activeFarmID: nil, from: farms).map(\.id),
            farms.map(\.id)
        )
        XCTAssertTrue(
            FarmRouting.reviewCropChoices(
                activeFarmID: nil,
                proposedFarmID: nil,
                from: crops
            ).isEmpty
        )
        XCTAssertEqual(
            FarmRouting.reviewCropChoices(
                activeFarmID: nil,
                proposedFarmID: otherFarm.id,
                from: crops
            ).map(\.id),
            [otherCrop.id]
        )

        XCTAssertEqual(
            FarmRouting.reviewFarmChoices(activeFarmID: selectedFarm.id, from: farms).map(\.id),
            [selectedFarm.id]
        )
        XCTAssertTrue(
            FarmRouting.reviewCropChoices(
                activeFarmID: selectedFarm.id,
                proposedFarmID: otherFarm.id,
                from: crops
            ).isEmpty
        )
        XCTAssertEqual(
            FarmRouting.reviewCropChoices(
                activeFarmID: selectedFarm.id,
                proposedFarmID: selectedFarm.id,
                from: crops
            ).map(\.id),
            [selectedCrop.id]
        )
    }

    func testFarmScopeKeepsDashboardAndInboxRecordsSeparated() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let selectedFarm = Farm(name: "Selected farm", location: "Demo Region")
        let otherFarm = Farm(name: "Other farm", location: "Demo Region")
        let selectedCrop = Crop(
            farm: selectedFarm,
            name: "Selected oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block A"
        )
        let otherCrop = Crop(
            farm: otherFarm,
            name: "Other oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block B"
        )
        let legacyCrop = Crop(
            farm: selectedFarm,
            name: "Legacy coffee",
            type: .kopi,
            currentStage: .harvest,
            blockLabel: "Legacy block"
        )
        context.insert(selectedFarm)
        context.insert(otherFarm)
        context.insert(selectedCrop)
        context.insert(otherCrop)
        context.insert(legacyCrop)

        let selectedDraft = makePendingDraft(
            farm: selectedFarm,
            crop: selectedCrop,
            fingerprint: "selected-farm-draft"
        )
        let otherDraft = makePendingDraft(
            farm: otherFarm,
            crop: otherCrop,
            fingerprint: "other-farm-draft"
        )
        let legacyDraft = makePendingDraft(
            farm: selectedFarm,
            crop: legacyCrop,
            fingerprint: "legacy-crop-draft"
        )
        let unassignedEvidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Evidence awaiting a farm",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_200),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_200),
            contentFingerprint: "unassigned-draft"
        )
        let unassignedDraft = ExtractionDraft.manualFallback(
            evidence: unassignedEvidence,
            failureMessage: "Choose an active farm before assigning this evidence."
        )
        context.insert(selectedDraft.evidence!)
        context.insert(selectedDraft)
        context.insert(otherDraft.evidence!)
        context.insert(otherDraft)
        context.insert(legacyDraft.evidence!)
        context.insert(legacyDraft)
        context.insert(unassignedEvidence)
        context.insert(unassignedDraft)

        let selectedActivity = try Activity.confirm(draft: selectedDraft, in: context)
        let otherActivity = try Activity.confirm(draft: otherDraft, in: context)
        let legacyActivity = try Activity.confirm(draft: legacyDraft, in: context)
        let scopedActivities = FarmRouting.activities(
            activeFarmID: selectedFarm.id,
            from: [otherActivity, selectedActivity]
        )
        let scopedDrafts = FarmRouting.inboxDrafts(
            activeFarmID: selectedFarm.id,
            from: [otherDraft, unassignedDraft, selectedDraft]
        )

        XCTAssertEqual(scopedActivities.map(\.id), [selectedActivity.id])
        XCTAssertEqual(Set(scopedDrafts.map(\.id)), [selectedDraft.id, unassignedDraft.id])
        XCTAssertFalse(scopedDrafts.contains { $0.id == otherDraft.id })

        let betaCrops = [selectedCrop, otherCrop, legacyCrop]
        XCTAssertEqual(
            FarmRouting.activities(
                activeFarmID: selectedFarm.id,
                from: [otherActivity, legacyActivity, selectedActivity],
                crops: betaCrops
            ).map(\.id),
            [selectedActivity.id]
        )
        XCTAssertEqual(
            Set(FarmRouting.inboxDrafts(
                activeFarmID: selectedFarm.id,
                from: [otherDraft, legacyDraft, unassignedDraft, selectedDraft],
                crops: betaCrops
            ).map(\.id)),
            [selectedDraft.id, unassignedDraft.id]
        )
        XCTAssertFalse(
            RulesEngine.needsAttention(
                activities: [legacyActivity],
                crops: [legacyCrop],
                asOf: Date(timeIntervalSince1970: 1_800_000_000)
            ).contains { $0.cropID == legacyCrop.id }
        )
    }

    func testSharedImportRoutesOnlyToExplicitActiveFarm() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let selectedFarm = Farm(name: "Selected farm", location: "Demo Region")
        let otherFarm = Farm(name: "Other farm", location: "Demo Region")
        let selectedCrop = Crop(
            farm: selectedFarm,
            name: "Selected oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block A"
        )
        let otherCrop = Crop(
            farm: otherFarm,
            name: "Other oil palm",
            type: .sawit,
            currentStage: .harvest,
            blockLabel: "Block B"
        )
        context.insert(selectedFarm)
        context.insert(otherFarm)
        context.insert(selectedCrop)
        context.insert(otherCrop)
        try context.save()

        let payload = SharedInboxPayload(
            envelope: SharedInboxEnvelope(
                id: UUID(),
                rawText: "Harvested selected oil palm",
                imageFilename: nil,
                createdAt: Date(timeIntervalSince1970: 1_700_000_300)
            ),
            imageData: nil
        )
        var consumedIDs: [UUID] = []

        await SharedInboxImporter.importPayloads(
            [payload],
            in: context,
            activeFarmID: selectedFarm.id,
            extractor: { input, destination in
                XCTAssertEqual(destination.farmID, selectedFarm.id)
                XCTAssertEqual(destination.crops.map(\.id), [selectedCrop.id])
                return ExtractionOutcome(
                    proposals: [
                        ExtractionProposal(
                            farmID: destination.farmID,
                            cropID: destination.crops.first?.id,
                            activityType: .harvest,
                            date: input.capturedAt,
                            quantity: 900,
                            unit: "kg",
                            pricePerUnit: nil,
                            totalValue: nil,
                            notes: input.text,
                            confidence: .high,
                            observedFields: ["quantity", "unit"],
                            inferredFields: ["farm", "crop"]
                        )
                    ],
                    mode: .deterministicDemo,
                    model: "test-extractor"
                )
            },
            consume: { consumedIDs.append($0.id) }
        )

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let imported = try XCTUnwrap(drafts.first { $0.evidenceID == payload.id })
        XCTAssertEqual(imported.proposedFarmID, selectedFarm.id)
        XCTAssertEqual(imported.proposedCropID, selectedCrop.id)
        XCTAssertEqual(consumedIDs, [payload.id])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
    }

    func testSharedImportWithoutActiveFarmCreatesUnassignedReviewDraft() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let payload = SharedInboxPayload(
            envelope: SharedInboxEnvelope(
                id: UUID(),
                rawText: "Unassigned field evidence",
                imageFilename: nil,
                createdAt: Date(timeIntervalSince1970: 1_700_000_400)
            ),
            imageData: nil
        )
        var consumedIDs: [UUID] = []

        await SharedInboxImporter.importPayloads(
            [payload],
            in: context,
            activeFarmID: nil,
            extractor: { _, _ in
                XCTFail("Extraction must not run without an explicitly selected farm.")
                return ExtractionOutcome(proposals: [], mode: .deterministicDemo, model: "unused")
            },
            consume: { consumedIDs.append($0.id) }
        )

        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let imported = try XCTUnwrap(drafts.first { $0.evidenceID == payload.id })
        XCTAssertNil(imported.proposedFarmID)
        XCTAssertNil(imported.proposedCropID)
        XCTAssertEqual(imported.status, .failed)
        XCTAssertNotNil(imported.failureMessage)
        XCTAssertEqual(consumedIDs, [payload.id])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Activity>()), 0)
    }

    func testRecoveredSourceStillBecomesVisibleDuplicate() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let text = "Repeated share evidence"
        let fingerprint = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
        let payloadID = UUID()
        let original = SourceEvidence(
            kind: .text, channel: .shareExtension, rawText: text,
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_000),
            contentFingerprint: fingerprint
        )
        // Simulates a process interruption after the source save but before its
        // draft save; the queued payload must not be extracted on recovery.
        let recoveredSource = SourceEvidence(
            id: payloadID, kind: .text, channel: .shareExtension, rawText: text,
            capturedAt: Date(timeIntervalSince1970: 1_700_000_100),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: fingerprint
        )
        context.insert(original)
        context.insert(recoveredSource)
        try context.save()
        let payload = SharedInboxPayload(
            envelope: SharedInboxEnvelope(id: payloadID, rawText: text, imageFilename: nil, createdAt: recoveredSource.capturedAt),
            imageData: nil
        )
        var consumedIDs: [UUID] = []

        await SharedInboxImporter.importPayloads(
            [payload], in: context, activeFarmID: nil,
            extractor: { _, _ in XCTFail("Recovered semantic duplicates must not be extracted."); return self.testExtractionOutcome },
            consume: { consumedIDs.append($0.id) }
        )

        let draft = try XCTUnwrap(
            try context.fetch(FetchDescriptor<ExtractionDraft>()).first { $0.evidenceID == payloadID }
        )
        XCTAssertEqual(draft.status, .duplicate)
        XCTAssertEqual(draft.duplicateOfEvidenceID, original.id)
        XCTAssertEqual(consumedIDs, [payloadID])
    }

    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: configuration
        )
    }

    private var testExtractionInput: ExtractionInput {
        ExtractionInput(
            text: "Harvested oil palm",
            imageData: nil,
            imageMIMEType: "image/jpeg",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    private var testExtractionDestination: ExtractionDestination {
        ExtractionDestination(
            farmID: UUID(uuidString: "90000000-0000-0000-0000-000000000001")!,
            farmName: "Kebun Keluarga",
            crops: [(
                id: UUID(uuidString: "90000000-0000-0000-0000-000000000002")!,
                name: "Oil palm",
                type: .sawit,
                block: "Palm block"
            )]
        )
    }

    private var testExtractionOutcome: ExtractionOutcome {
        ExtractionOutcome(
            proposals: [
                ExtractionProposal(
                    farmID: testExtractionDestination.farmID,
                    cropID: testExtractionDestination.crops[0].id,
                    activityType: .harvest,
                    date: testExtractionInput.capturedAt,
                    quantity: 900,
                    unit: "kg",
                    pricePerUnit: nil,
                    totalValue: nil,
                    notes: testExtractionInput.text,
                    confidence: .high,
                    observedFields: ["quantity", "unit"],
                    inferredFields: ["farm", "crop"]
                )
            ],
            mode: .deterministicDemo,
            model: "test-extractor"
        )
    }

    private var legacyPendingEvidenceID: UUID {
        UUID(uuidString: "61000000-0000-0000-0000-000000000003")!
    }

    private var legacyPendingDraftID: UUID {
        UUID(uuidString: "71000000-0000-0000-0000-000000000003")!
    }

    private var durianObservationDraftID: UUID {
        UUID(uuidString: "71000000-0000-0000-0000-000000000004")!
    }

    private var legacyPendingReceiptText: String {
        "Nota pupuk: NPK 12 sak untuk Blok D/E, total Rp 3.840.000."
    }

    private func insertLegacyPendingInputFixture(
        in context: ModelContext,
        wasEditedByUser: Bool = false
    ) throws -> ExtractionDraft {
        try SeedData.seedIfEmpty(context)
        let farm = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Farm>()).first { $0.id == SeedData.farmID }
        )
        let palm = try XCTUnwrap(
            try context.fetch(FetchDescriptor<Crop>()).first { $0.id == SeedData.palmID }
        )
        let capturedAt = SeedData.makeDate(year: 2026, month: 7, day: 17, hour: 16, minute: 25)
        let evidence = SourceEvidence(
            id: legacyPendingEvidenceID,
            kind: .receipt,
            channel: .app,
            rawText: legacyPendingReceiptText,
            sender: "Input Supplier",
            capturedAt: capturedAt,
            receivedAt: capturedAt.addingTimeInterval(8 * 60),
            contentFingerprint: "synthetic-\(CP1Fixtures.legacyPendingReviewSeedVersion)-3",
            isSynthetic: true,
            seedVersion: CP1Fixtures.legacyPendingReviewSeedVersion
        )
        let draft = ExtractionDraft(
            id: legacyPendingDraftID,
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: palm.id,
            proposedActivityType: .buyInput,
            proposedDate: capturedAt,
            proposedQuantity: 12,
            proposedUnit: "sacks",
            proposedTotalValue: 3_840_000,
            proposedNotes: legacyPendingReceiptText,
            confidence: .medium,
            modelUsed: "deterministic-demo",
            wasEditedByUser: wasEditedByUser,
            createdAt: capturedAt.addingTimeInterval(8 * 60),
            isSynthetic: true,
            seedVersion: CP1Fixtures.legacyPendingReviewSeedVersion
        )
        context.insert(evidence)
        context.insert(draft)
        try context.save()
        return draft
    }

    private func makePendingDraft(farm: Farm, crop: Crop, fingerprint: String) -> ExtractionDraft {
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Harvested 900 kg",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
            contentFingerprint: fingerprint
        )
        return ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: .harvest,
            proposedDate: Date(timeIntervalSince1970: 1_700_000_000),
            proposedQuantity: 900,
            proposedUnit: "kg",
            confidence: .high
        )
    }
}
