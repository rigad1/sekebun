import Foundation
import SwiftData

@MainActor
enum SeedData {
    static let seedVersion = "generic-demo-v1"
    static let asOfDate = makeDate(year: 2026, month: 7, day: 18, hour: 9)

    static let farmID = uuid("10000000-0000-0000-0000-000000000001")
    static let durianID = uuid("20000000-0000-0000-0000-000000000001")
    static let coffeeID = uuid("20000000-0000-0000-0000-000000000002")
    static let palmID = uuid("20000000-0000-0000-0000-000000000003")
    static let riceID = uuid("20000000-0000-0000-0000-000000000004")

    static func seedIfEmpty(_ context: ModelContext) throws {
        guard try context.fetchCount(FetchDescriptor<Farm>()) == 0 else { return }

        do {
            try insertFixtures(into: context)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func insertFixtures(into context: ModelContext) throws {
        let farm = Farm(
            id: farmID,
            name: "Kebun Keluarga — Demo Region",
            location: "Demo Region",
            isSynthetic: true,
            seedVersion: seedVersion,
            createdAt: makeDate(year: 2025, month: 1, day: 4)
        )
        context.insert(farm)

        let crops = [
            Crop(
                id: durianID,
                farm: farm,
                name: "Durian",
                type: .durian,
                treeCount: 320,
                currentStage: .flowering,
                blockLabel: "Blok A & B",
                estimatedHarvestDate: makeDate(year: 2026, month: 11, day: 28),
                isSynthetic: true,
                seedVersion: seedVersion,
                createdAt: farm.createdAt
            ),
            Crop(
                id: coffeeID,
                farm: farm,
                name: "Arabica coffee",
                type: .kopi,
                areaHa: 4.2,
                currentStage: .harvest,
                blockLabel: "Blok C",
                estimatedHarvestDate: makeDate(year: 2026, month: 8, day: 20),
                isSynthetic: true,
                seedVersion: seedVersion,
                createdAt: farm.createdAt
            ),
            Crop(
                id: palmID,
                farm: farm,
                name: "Oil palm",
                type: .sawit,
                areaHa: 6.1,
                currentStage: .harvest,
                blockLabel: "Blok D & E",
                estimatedHarvestDate: makeDate(year: 2026, month: 7, day: 29),
                isSynthetic: true,
                seedVersion: seedVersion,
                createdAt: farm.createdAt
            ),
            Crop(
                id: riceID,
                farm: farm,
                name: "Rice",
                type: .padi,
                areaHa: 2.8,
                currentStage: .growing,
                blockLabel: "Blok F",
                estimatedHarvestDate: makeDate(year: 2026, month: 9, day: 14),
                isSynthetic: true,
                seedVersion: seedVersion,
                createdAt: farm.createdAt
            )
        ]
        for crop in crops {
            context.insert(crop)
        }

        let activityFixtures: [SeedActivity] = [
            .init(
                idSuffix: 1,
                cropID: palmID,
                type: .sell,
                date: makeDate(year: 2026, month: 7, day: 17),
                quantity: 1_200,
                unit: "kg",
                pricePerUnit: 2_400,
                totalValue: 2_880_000,
                text: "Jual 1,2 ton TBS sawit harga Rp 2.400/kg kemarin",
                sender: "Field Coordinator",
                confidence: .high
            ),
            .init(
                idSuffix: 2,
                cropID: palmID,
                type: .sell,
                date: makeDate(year: 2026, month: 7, day: 4),
                quantity: 1_500,
                unit: "kg",
                pricePerUnit: 2_380,
                totalValue: 3_570_000,
                text: "TBS Blok D/E 1.500 kg, diterima Rp 3.570.000",
                sender: "Field Coordinator",
                confidence: .high
            ),
            .init(
                idSuffix: 3,
                cropID: durianID,
                type: .spray,
                date: makeDate(year: 2026, month: 6, day: 30),
                quantity: 18,
                unit: "liters",
                totalValue: 640_000,
                text: "Semprot bunga durian Blok A dan B, 18 liter.",
                sender: "Field Manager",
                confidence: .medium
            ),
            .init(
                idSuffix: 4,
                cropID: coffeeID,
                type: .harvest,
                date: makeDate(year: 2026, month: 7, day: 12),
                quantity: 386,
                unit: "kg",
                text: "Coffee cherry picked from Blok C: 386 kg.",
                sender: "Farm Administrator",
                confidence: .high
            ),
            .init(
                idSuffix: 5,
                cropID: riceID,
                type: .buyInput,
                date: makeDate(year: 2026, month: 7, day: 8),
                quantity: 6,
                unit: "sacks",
                totalValue: 1_250_000,
                text: "Beli benih dan pupuk padi, enam sak. Total 1.250.000.",
                sender: "Field Reporter",
                confidence: .medium
            ),
            .init(
                idSuffix: 6,
                cropID: durianID,
                type: .observation,
                date: makeDate(year: 2026, month: 7, day: 15),
                text: "Bunga mulai rapat di Blok B; beberapa daun ada bercak.",
                sender: "Field Manager",
                confidence: .low
            ),
            .init(
                idSuffix: 7,
                cropID: coffeeID,
                type: .sell,
                date: makeDate(year: 2026, month: 7, day: 14),
                quantity: 210,
                unit: "kg",
                pricePerUnit: 73_000,
                totalValue: 15_330_000,
                text: "Sold 210 kg green bean at Rp73.000/kg; payment pending.",
                sender: "Farm Administrator",
                confidence: .medium
            ),
            .init(
                idSuffix: 8,
                cropID: riceID,
                type: .fertilize,
                date: makeDate(year: 2026, month: 7, day: 10),
                quantity: 4,
                unit: "sacks",
                text: "Pupuk Blok F selesai, empat sak.",
                sender: "Field Reporter",
                confidence: .high
            )
        ]

        for fixture in activityFixtures {
            let evidenceID = uuid(String(format: "30000000-0000-0000-0000-%012d", fixture.idSuffix))
            let draftID = uuid(String(format: "40000000-0000-0000-0000-%012d", fixture.idSuffix))
            let activityID = uuid(String(format: "50000000-0000-0000-0000-%012d", fixture.idSuffix))
            let receivedAt = fixture.date.addingTimeInterval(2 * 60 * 60)

            let evidence = SourceEvidence(
                id: evidenceID,
                kind: .text,
                channel: .app,
                rawText: fixture.text,
                sender: fixture.sender,
                capturedAt: fixture.date,
                receivedAt: receivedAt,
                contentFingerprint: "synthetic-\(seedVersion)-\(fixture.idSuffix)",
                isSynthetic: true,
                seedVersion: seedVersion
            )
            context.insert(evidence)

            let draft = ExtractionDraft(
                id: draftID,
                evidence: evidence,
                proposedFarmID: farmID,
                proposedCropID: fixture.cropID,
                proposedActivityType: fixture.type,
                proposedDate: fixture.date,
                proposedQuantity: fixture.quantity,
                proposedUnit: fixture.unit,
                proposedPricePerUnit: fixture.pricePerUnit,
                proposedTotalValue: fixture.totalValue,
                proposedNotes: fixture.text,
                confidence: fixture.confidence,
                modelUsed: "fixture",
                createdAt: receivedAt,
                isSynthetic: true,
                seedVersion: seedVersion
            )
            context.insert(draft)
            _ = try Activity.confirm(
                draft: draft,
                in: context,
                activityID: activityID,
                confirmedAt: receivedAt.addingTimeInterval(60),
                saveChanges: false
            )
        }
    }

    static func makeDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 8,
        minute: Int = 0
    ) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(
            from: DateComponents(
                timeZone: calendar.timeZone,
                year: year,
                month: month,
                day: day,
                hour: hour,
                minute: minute
            )
        )!
    }

    private static func uuid(_ string: String) -> UUID {
        UUID(uuidString: string)!
    }
}

private struct SeedActivity {
    let idSuffix: Int
    let cropID: UUID
    let type: ActivityType
    let date: Date
    var quantity: Double? = nil
    var unit: String? = nil
    var pricePerUnit: Int? = nil
    var totalValue: Int? = nil
    let text: String
    let sender: String
    let confidence: ExtractionConfidence
}
