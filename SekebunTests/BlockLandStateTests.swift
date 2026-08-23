import SwiftData
import XCTest
@testable import Sekebun

/// CP-A invariants: a block belongs to exactly one crop, land state is a fold over
/// confirmed records rather than a stored flag, and a store written before blocks
/// existed still opens.
@MainActor
final class BlockLandStateTests: XCTestCase {

    // MARK: - Routing

    func testConfirmingABlockFromAnotherCropThrowsDestinationMismatch() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
        let durian = Crop(farm: farm, name: "Durian", type: .durian, currentStage: .growing, blockLabel: "Blok A")
        let durianBlock = Block(crop: durian, label: "A", areaHa: 4)
        context.insert(farm)
        context.insert(palm)
        context.insert(durian)
        context.insert(durianBlock)

        // The draft routes to the palm crop but carries a durian block.
        let draft = makeLandDraft(
            farm: farm,
            cropID: palm.id,
            blockID: durianBlock.id,
            type: .clearLand,
            hectares: 3,
            fingerprint: "block-mismatch",
            in: context
        )

        XCTAssertThrowsError(try Activity.confirm(draft: draft, in: context)) { error in
            XCTAssertEqual(error as? ConfirmationError, .destinationMismatch("block"))
        }
        XCTAssertEqual(try context.fetch(FetchDescriptor<Activity>()).count, 0)
    }

    func testConfirmingABlockWithoutACropThrowsRatherThanRoutingFarmWide() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
        let block = Block(crop: palm, label: "B", areaHa: 10)
        context.insert(farm)
        context.insert(palm)
        context.insert(block)

        let draft = makeLandDraft(
            farm: farm,
            cropID: nil,
            blockID: block.id,
            type: .clearLand,
            hectares: 3,
            fingerprint: "block-without-crop",
            in: context
        )

        XCTAssertThrowsError(try Activity.confirm(draft: draft, in: context)) { error in
            XCTAssertEqual(error as? ConfirmationError, .destinationMismatch("block"))
        }
    }

    func testConfirmingAnUnknownBlockThrowsDestinationMissing() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
        context.insert(farm)
        context.insert(palm)

        let draft = makeLandDraft(
            farm: farm,
            cropID: palm.id,
            blockID: UUID(),
            type: .clearLand,
            hectares: 3,
            fingerprint: "block-missing",
            in: context
        )

        XCTAssertThrowsError(try Activity.confirm(draft: draft, in: context)) { error in
            XCTAssertEqual(error as? ConfirmationError, .destinationMissing("block"))
        }
    }

    func testConfirmedLandRecordKeepsItsBlock() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "Blok B")
        let block = Block(crop: palm, label: "B", areaHa: 10)
        context.insert(farm)
        context.insert(palm)
        context.insert(block)

        let draft = makeLandDraft(
            farm: farm,
            cropID: palm.id,
            blockID: block.id,
            type: .clearLand,
            hectares: 3,
            fingerprint: "block-confirm",
            in: context
        )

        let activity = try Activity.confirm(draft: draft, in: context)
        XCTAssertEqual(activity.blockID, block.id)
        XCTAssertEqual(activity.block?.id, block.id)
        XCTAssertEqual(activity.activityType, .clearLand)
    }

    // MARK: - Land state

    func testLandStatePartitionsTheBlockIntoReplantedClearedAndUntouched() {
        let state = LandStateReducer.fold(
            areaHa: 10,
            records: [
                record(.clearLand, 3, day: 1),
                record(.plant, 1, day: 2)
            ]
        )

        XCTAssertEqual(state.clearedHa, 3, accuracy: 0.0001)
        XCTAssertEqual(state.replantedHa, 1, accuracy: 0.0001)
        XCTAssertEqual(state.clearedAwaitingHa, 2, accuracy: 0.0001)
        XCTAssertEqual(state.untouchedHa, 7, accuracy: 0.0001)
        XCTAssertEqual(
            state.replantedHa + state.clearedAwaitingHa + state.untouchedHa,
            state.areaHa,
            accuracy: 0.0001
        )
        XCTAssertFalse(state.isOverReported)
    }

    func testOverReportedClearingClampsToTheBlockAndStaysVisible() {
        let state = LandStateReducer.fold(
            areaHa: 10,
            records: [
                record(.clearLand, 7, day: 1),
                record(.clearLand, 6, day: 2)
            ]
        )

        XCTAssertEqual(state.clearedHa, 10, accuracy: 0.0001)
        XCTAssertEqual(state.untouchedHa, 0, accuracy: 0.0001)
        XCTAssertTrue(state.isOverReported, "Over-reporting is clamped but never hidden.")
    }

    func testPlantingImpliesClearingSoNoHectareIsBothReplantedAndUntouched() {
        let state = LandStateReducer.fold(
            areaHa: 10,
            records: [record(.plant, 4, day: 1)]
        )

        XCTAssertEqual(state.clearedHa, 4, accuracy: 0.0001)
        XCTAssertEqual(state.replantedHa, 4, accuracy: 0.0001)
        XCTAssertEqual(state.clearedAwaitingHa, 0, accuracy: 0.0001)
        XCTAssertEqual(state.untouchedHa, 6, accuracy: 0.0001)
    }

    func testReplantedNeverExceedsCleared() {
        let state = LandStateReducer.fold(
            areaHa: 5,
            records: [
                record(.clearLand, 2, day: 1),
                record(.plant, 9, day: 2)
            ]
        )

        XCTAssertLessThanOrEqual(state.replantedHa, state.clearedHa)
        XCTAssertEqual(state.clearedHa, 5, accuracy: 0.0001)
        XCTAssertTrue(state.isOverReported)
    }

    func testEmptyBlockReportsNoRecordsRatherThanZeroProgress() {
        let state = LandStateReducer.fold(areaHa: 10, records: [])
        XCTAssertFalse(state.hasAnyRecord)
        XCTAssertNil(state.latestRecordDate)
        XCTAssertEqual(state.untouchedHa, 10, accuracy: 0.0001)
    }

    func testLandStateIsMonotonicAcrossAsOfDates() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "Blok B")
        let block = Block(crop: palm, label: "B", areaHa: 10)
        context.insert(farm)
        context.insert(palm)
        context.insert(block)

        for (index, hectares) in [2.0, 3.0, 1.5].enumerated() {
            let draft = makeLandDraft(
                farm: farm,
                cropID: palm.id,
                blockID: block.id,
                type: .clearLand,
                hectares: hectares,
                fingerprint: "monotonic-\(index)",
                date: day(index + 1),
                in: context
            )
            _ = try Activity.confirm(draft: draft, in: context)
        }

        let activities = try context.fetch(FetchDescriptor<Activity>())
        let afterFirst = LandStateReducer.of(block: block, activities: activities, asOf: day(1))
        let afterSecond = LandStateReducer.of(block: block, activities: activities, asOf: day(2))
        let afterThird = LandStateReducer.of(block: block, activities: activities, asOf: day(3))

        XCTAssertEqual(afterFirst.clearedHa, 2, accuracy: 0.0001)
        XCTAssertEqual(afterSecond.clearedHa, 5, accuracy: 0.0001)
        XCTAssertEqual(afterThird.clearedHa, 6.5, accuracy: 0.0001)
        XCTAssertLessThanOrEqual(afterFirst.clearedHa, afterSecond.clearedHa)
        XCTAssertLessThanOrEqual(afterSecond.clearedHa, afterThird.clearedHa)
    }

    func testLandRecordInAnUnknownUnitContributesNothing() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "Blok B")
        let block = Block(crop: palm, label: "B", areaHa: 10)
        context.insert(farm)
        context.insert(palm)
        context.insert(block)

        let draft = makeLandDraft(
            farm: farm,
            cropID: palm.id,
            blockID: block.id,
            type: .clearLand,
            hectares: 3,
            unit: "kg",
            fingerprint: "wrong-unit",
            in: context
        )
        _ = try Activity.confirm(draft: draft, in: context)

        let activities = try context.fetch(FetchDescriptor<Activity>())
        let state = LandStateReducer.of(block: block, activities: activities)
        XCTAssertEqual(state.clearedHa, 0, "A quantity in kg is not silently read as hectares.")
    }

    func testLandStateAcrossBlocksSumsTheCropWithoutDoubleCounting() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .preparation, blockLabel: "Blok A–B")
        let blockA = Block(crop: palm, label: "A", areaHa: 10, displayOrder: 0)
        let blockB = Block(crop: palm, label: "B", areaHa: 10, displayOrder: 1)
        context.insert(farm)
        context.insert(palm)
        context.insert(blockA)
        context.insert(blockB)

        for (index, block) in [blockA, blockB].enumerated() {
            let draft = makeLandDraft(
                farm: farm,
                cropID: palm.id,
                blockID: block.id,
                type: .clearLand,
                hectares: 4,
                fingerprint: "across-\(index)",
                in: context
            )
            _ = try Activity.confirm(draft: draft, in: context)
        }

        let activities = try context.fetch(FetchDescriptor<Activity>())
        let crop = LandStateReducer.across(blocks: [blockA, blockB], activities: activities)
        XCTAssertEqual(crop.areaHa, 20, accuracy: 0.0001)
        XCTAssertEqual(crop.clearedHa, 8, accuracy: 0.0001)
        XCTAssertEqual(crop.untouchedHa, 12, accuracy: 0.0001)
        XCTAssertEqual(crop.recordCount, 2)
    }

    // MARK: - Extraction vocabulary

    func testDeterministicExtractionRoutesNamedBlockAndReadsHectares() async throws {
        let farmID = UUID()
        let cropID = UUID()
        let blockID = UUID()
        let destination = ExtractionDestination(
            farmID: farmID,
            farmName: "Kebun Keluarga",
            crops: [(id: cropID, name: "Oil palm", type: .sawit, block: "Blok A–E")],
            blocks: [
                .init(id: blockID, cropID: cropID, label: "B", areaHa: 10),
                .init(id: UUID(), cropID: cropID, label: "C", areaHa: 10)
            ]
        )
        let input = ExtractionInput(
            text: "Blok B land clearing selesai 3 hektar, upah 4.5jt",
            imageData: nil,
            imageMIMEType: "image/jpeg",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let outcome = await ExtractionService.shared.extract(input, destination: destination)
        let proposal = try XCTUnwrap(outcome.proposals.first)

        XCTAssertEqual(proposal.activityType, .clearLand)
        XCTAssertEqual(proposal.blockID, blockID)
        XCTAssertEqual(proposal.cropID, cropID)
        XCTAssertEqual(proposal.quantity, 3)
        XCTAssertEqual(proposal.unit, "ha")
    }

    func testUnmatchedBlockWordingStaysUnassignedAndKeepsTheOriginalText() async throws {
        let farmID = UUID()
        let cropID = UUID()
        let destination = ExtractionDestination(
            farmID: farmID,
            farmName: "Kebun Keluarga",
            crops: [(id: cropID, name: "Oil palm", type: .sawit, block: "Blok A–E")],
            blocks: [.init(id: UUID(), cropID: cropID, label: "B", areaHa: 10)]
        )
        let text = "Blok Timur land clearing selesai 3 hektar"
        let input = ExtractionInput(
            text: text,
            imageData: nil,
            imageMIMEType: "image/jpeg",
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let outcome = await ExtractionService.shared.extract(input, destination: destination)
        let proposal = try XCTUnwrap(outcome.proposals.first)

        XCTAssertNil(proposal.blockID, "An unknown zone stays unassigned rather than routed to Block B.")
        XCTAssertEqual(proposal.notes, text)
    }

    func testDestinationCarriesBlocksOnlyForScopedCrops() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let farm = Farm(name: "Test farm", location: "Demo Region")
        let palm = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
        let coffee = Crop(farm: farm, name: "Coffee", type: .kopi, currentStage: .harvest, blockLabel: "Blok C")
        let palmBlock = Block(crop: palm, label: "D", areaHa: 10)
        let coffeeBlock = Block(crop: coffee, label: "C", areaHa: 2)
        for model in [farm as any PersistentModel, palm, coffee, palmBlock, coffeeBlock] {
            context.insert(model)
        }

        let destination = try XCTUnwrap(
            FarmRouting.destination(activeFarmID: farm.id, farms: [farm], crops: [palm, coffee])
        )
        XCTAssertEqual(destination.blocks.map(\.id), [palmBlock.id])
        XCTAssertTrue(FarmRouting.reviewBlockChoices(proposedCropID: nil, from: [palm]).isEmpty)
        XCTAssertEqual(
            FarmRouting.reviewBlockChoices(proposedCropID: palm.id, from: [palm, coffee]).map(\.id),
            [palmBlock.id]
        )
    }

    // MARK: - Migration

    func testStoreWrittenBeforeBlocksExistedStillOpensUnderTheCurrentSchema() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("store")
        defer { try? FileManager.default.removeItem(at: storeURL) }

        let farmID = UUID()
        do {
            let container = try ModelContainer(
                for: Schema(SekebunSchemaV1.models),
                configurations: ModelConfiguration(url: storeURL)
            )
            let context = container.mainContext
            let farm = Farm(id: farmID, name: "Legacy farm", location: "Demo Region")
            let crop = Crop(farm: farm, name: "Oil palm", type: .sawit, currentStage: .harvest, blockLabel: "Blok D")
            let evidence = SourceEvidence(
                kind: .text,
                channel: .app,
                rawText: "Panen Blok D 1.420 kg TBS",
                capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
                receivedAt: Date(timeIntervalSince1970: 1_700_000_100),
                contentFingerprint: "legacy-v1-harvest"
            )
            let draft = ExtractionDraft(
                evidence: evidence,
                proposedFarmID: farm.id,
                proposedCropID: crop.id,
                proposedActivityType: .harvest,
                proposedDate: Date(timeIntervalSince1970: 1_700_000_000),
                proposedQuantity: 1_420,
                proposedUnit: "kg",
                confidence: .high
            )
            context.insert(farm)
            context.insert(crop)
            context.insert(evidence)
            context.insert(draft)
            _ = try Activity.confirm(draft: draft, in: context)
        }

        let reopened = try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = reopened.mainContext
        let activity = try XCTUnwrap(try context.fetch(FetchDescriptor<Activity>()).first)
        XCTAssertEqual(activity.farmID, farmID)
        XCTAssertNil(activity.blockID, "Legacy rows read back unassigned, never guessed into a zone.")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Block>()).count, 0)

        let draft = try XCTUnwrap(try context.fetch(FetchDescriptor<ExtractionDraft>()).first)
        XCTAssertNil(draft.proposedBlockID)
    }

    // MARK: - Support

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(SekebunSchema.current),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func day(_ offset: Int) -> Date {
        Date(timeIntervalSince1970: 1_700_000_000 + Double(offset) * 86_400)
    }

    private func record(_ type: ActivityType, _ hectares: Double, day offset: Int) -> LandStateReducer.LandRecord {
        LandStateReducer.LandRecord(type: type, hectares: hectares, date: day(offset))
    }

    private func makeLandDraft(
        farm: Farm,
        cropID: UUID?,
        blockID: UUID?,
        type: ActivityType,
        hectares: Double,
        unit: String = "ha",
        fingerprint: String,
        date: Date? = nil,
        in context: ModelContext
    ) -> ExtractionDraft {
        let recordedAt = date ?? Date(timeIntervalSince1970: 1_700_000_000)
        let evidence = SourceEvidence(
            kind: .text,
            channel: .app,
            rawText: "Land clearing \(hectares) hektar",
            capturedAt: recordedAt,
            receivedAt: recordedAt,
            contentFingerprint: fingerprint
        )
        let draft = ExtractionDraft(
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: cropID,
            proposedBlockID: blockID,
            proposedActivityType: type,
            proposedDate: recordedAt,
            proposedQuantity: hectares,
            proposedUnit: unit,
            confidence: .high
        )
        context.insert(evidence)
        context.insert(draft)
        return draft
    }
}
