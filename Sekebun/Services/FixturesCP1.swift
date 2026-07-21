import Foundation
import SwiftData

/// Deterministic, synthetic demo records for the seeded dashboard.
///
/// The original CP1 records are preserved byte-for-byte and are supplemented by
/// a 14-month assumed history ending 18 July 2026. Nothing in this dataset is an
/// observed farm fact; provenance stays attached to every generated activity.
@MainActor
enum CP1Fixtures {
    static let seedVersion = "sekebun-cp1-2701-v1"
    static let historySeedVersion = "sekebun-cp3-history-2701-v1"
    static let palmScaleSeedVersion = "sekebun-palm-60ha-2701-v1"
    static let operationalAttentionSeedVersion = "sekebun-demo-actions-2701-v1"
    static let cp8SeedVersion = "sekebun-cp8-crop-archetypes-v2"
    static let pendingReviewSeedVersion = "sekebun-cp4-pending-review-v1"
    static let asOfDate = date(2026, 7, 18, hour: 9)
    static let windowStart = date(2025, 6, 1)

    static func seedIfNeeded(in context: ModelContext) throws {
        try SeedData.seedIfEmpty(context)

        let existingActivities = try context.fetch(FetchDescriptor<Activity>())
        let existingDrafts = try context.fetch(FetchDescriptor<ExtractionDraft>())
        let existingDraftIDs = Set(existingDrafts.map(\.id))
        let missingPendingFixtures = pendingReviewFixtures.filter {
            !existingDraftIDs.contains(uuid(prefix: "71", suffix: $0.id))
        }
        let hasCP8 = existingActivities.contains(where: { $0.seedVersion == cp8SeedVersion })
        let needsCP1 = !existingActivities.contains(where: { $0.seedVersion == seedVersion })
        let needsHistory = !existingActivities.contains(where: { $0.seedVersion == historySeedVersion })
        let needsPalmScale = !hasCP8 && !existingActivities.contains(where: { $0.seedVersion == palmScaleSeedVersion })
        let needsOperationalAttention = !hasCP8 && !existingActivities.contains(where: { $0.seedVersion == operationalAttentionSeedVersion })
        let needsCP8 = !hasCP8
        guard needsCP1 || needsHistory || needsPalmScale || needsOperationalAttention || needsCP8 || !missingPendingFixtures.isEmpty else { return }

        let farms = try context.fetch(FetchDescriptor<Farm>())
        guard let farm = farms.first(where: { $0.id == SeedData.farmID }) else {
            throw CP1FixtureError.missingFarm
        }

        let crops = try context.fetch(FetchDescriptor<Crop>())
        let cropsByID = Dictionary(uniqueKeysWithValues: crops.map { ($0.id, $0) })

        do {
            // Scenario input, not an observed fact: the demo oil-palm operation is
            // modeled as 60 productive hectares so its estate-scale records and
            // owner-facing YTD revenue tell one coherent story.
            cropsByID[SeedData.palmID]?.areaHa = 60
            cropsByID[SeedData.durianID]?.currentStage = .growing
            cropsByID[SeedData.durianID]?.treeCount = 320
            cropsByID[SeedData.durianID]?.estimatedHarvestDate = date(2027, 11, 1)
            if needsCP1 {
                for fixture in cp1ActivityFixtures {
                    guard let crop = cropsByID[fixture.cropID] else {
                        throw CP1FixtureError.missingCrop(fixture.cropID)
                    }
                    try insert(fixture, seedVersion: seedVersion, farm: farm, crop: crop, in: context)
                }
            }
            if needsHistory {
                for fixture in historicalActivityFixtures {
                    guard let crop = cropsByID[fixture.cropID] else {
                        throw CP1FixtureError.missingCrop(fixture.cropID)
                    }
                    try insert(fixture, seedVersion: historySeedVersion, farm: farm, crop: crop, in: context)
                }
            }
            if needsPalmScale {
                for fixture in palmScaleFixtures {
                    guard let crop = cropsByID[fixture.cropID] else {
                        throw CP1FixtureError.missingCrop(fixture.cropID)
                    }
                    try insert(fixture, seedVersion: palmScaleSeedVersion, farm: farm, crop: crop, in: context)
                }
            }
            if needsOperationalAttention {
                for fixture in operationalAttentionFixtures {
                    guard let crop = cropsByID[fixture.cropID] else {
                        throw CP1FixtureError.missingCrop(fixture.cropID)
                    }
                    try insert(fixture, seedVersion: operationalAttentionSeedVersion, farm: farm, crop: crop, in: context)
                }
            }
            if needsCP8 {
                try replaceSyntheticPalmAndDurianHistory(in: context)
                for fixture in cp8ActivityFixtures {
                    guard let crop = cropsByID[fixture.cropID] else {
                        throw CP1FixtureError.missingCrop(fixture.cropID)
                    }
                    try insert(fixture, seedVersion: cp8SeedVersion, farm: farm, crop: crop, in: context)
                }
            }
            for fixture in missingPendingFixtures {
                guard let crop = cropsByID[fixture.cropID] else {
                    throw CP1FixtureError.missingCrop(fixture.cropID)
                }
                insertPendingReview(fixture, farm: farm, crop: crop, in: context)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    static func needsAttention(in context: ModelContext) throws -> [AttentionItem] {
        let activities = try context.fetch(FetchDescriptor<Activity>())
        let crops = try context.fetch(FetchDescriptor<Crop>())
        return RulesEngine.needsAttention(
            activities: activities,
            crops: crops,
            asOf: asOfDate
        )
    }

    static let fixtureActivityCount = cp8ActivityFixtures.count + coffeeHistory.count + riceHistory.count
    static let historicalActivityCount = historicalActivityFixtures.count
    static let bundledImageCount = Set(cp1ActivityFixtures.compactMap(\.imageName)).count
    static let pendingReviewFixtureCount = pendingReviewFixtures.count

    private static func insert(
        _ fixture: FixtureActivity,
        seedVersion: String,
        farm: Farm,
        crop: Crop,
        in context: ModelContext
    ) throws {
        let capturedAt = date(
            fixture.year,
            fixture.month,
            fixture.day,
            hour: fixture.hour,
            minute: fixture.minute
        )
        let receivedAt = capturedAt.addingTimeInterval(12 * 60)
        let imageData = fixture.imageName.flatMap(loadBundledImage(named:))

        let evidence = SourceEvidence(
            id: uuid(prefix: "31", suffix: fixture.id),
            kind: fixture.imageName == nil ? .text : .screenshot,
            channel: .app,
            rawText: fixture.sourceText,
            imageData: imageData,
            sender: fixture.sender,
            capturedAt: capturedAt,
            receivedAt: receivedAt,
            contentFingerprint: "synthetic-\(seedVersion)-\(fixture.id)",
            isSynthetic: true,
            seedVersion: seedVersion
        )
        context.insert(evidence)

        let draft = ExtractionDraft(
            id: uuid(prefix: "41", suffix: fixture.id),
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: fixture.type,
            proposedDate: capturedAt,
            proposedQuantity: fixture.quantity,
            proposedUnit: fixture.unit,
            proposedPricePerUnit: fixture.pricePerUnit,
            proposedTotalValue: fixture.totalValue,
            proposedNotes: fixture.sourceText,
            confidence: fixture.confidence,
            modelUsed: "synthetic-fixture",
            createdAt: receivedAt,
            isSynthetic: true,
            seedVersion: seedVersion
        )
        context.insert(draft)

        _ = try Activity.confirm(
            draft: draft,
            in: context,
            activityID: uuid(prefix: "51", suffix: fixture.id),
            confirmedAt: receivedAt.addingTimeInterval(60),
            saveChanges: false
        )
    }

    /// CP8 deliberately changes the synthetic story. Remove only generated Sawit
    /// and Durian records (plus their evidence); user-confirmed and pending review
    /// records remain untouched.
    private static func replaceSyntheticPalmAndDurianHistory(in context: ModelContext) throws {
        let cropIDs = Set([SeedData.palmID, SeedData.durianID])
        let replaceableVersions = Set([
            SeedData.seedVersion,
            seedVersion,
            historySeedVersion,
            palmScaleSeedVersion,
            operationalAttentionSeedVersion,
            "sekebun-cp8-crop-archetypes-v1"
        ])
        let activities = try context.fetch(FetchDescriptor<Activity>()).filter {
            $0.isSynthetic
                && replaceableVersions.contains($0.seedVersion ?? "")
                && cropIDs.contains($0.cropID ?? UUID())
        }
        let evidenceIDs = Set(activities.map(\.evidenceID))
        for activity in activities { context.delete(activity) }
        let evidence = try context.fetch(FetchDescriptor<SourceEvidence>()).filter {
            evidenceIDs.contains($0.id)
        }
        for item in evidence { context.delete(item) }
    }

    /// Seeds reviewable evidence without creating an Activity. These proposals
    /// deliberately cross the operational boundary only after owner confirmation.
    private static func insertPendingReview(
        _ fixture: PendingReviewFixture,
        farm: Farm,
        crop: Crop,
        in context: ModelContext
    ) {
        let capturedAt = date(
            fixture.year,
            fixture.month,
            fixture.day,
            hour: fixture.hour,
            minute: fixture.minute
        )
        let receivedAt = capturedAt.addingTimeInterval(8 * 60)
        let evidence = SourceEvidence(
            id: uuid(prefix: "61", suffix: fixture.id),
            kind: fixture.evidenceKind,
            channel: .app,
            rawText: fixture.sourceText,
            sender: fixture.sender,
            capturedAt: capturedAt,
            receivedAt: receivedAt,
            contentFingerprint: "synthetic-\(pendingReviewSeedVersion)-\(fixture.id)",
            isSynthetic: true,
            seedVersion: pendingReviewSeedVersion
        )
        context.insert(evidence)

        let draft = ExtractionDraft(
            id: uuid(prefix: "71", suffix: fixture.id),
            evidence: evidence,
            proposedFarmID: farm.id,
            proposedCropID: crop.id,
            proposedActivityType: fixture.type,
            proposedDate: capturedAt,
            proposedQuantity: fixture.quantity,
            proposedUnit: fixture.unit,
            proposedPricePerUnit: fixture.pricePerUnit,
            proposedTotalValue: fixture.totalValue,
            proposedNotes: fixture.proposedNotes ?? fixture.sourceText,
            confidence: fixture.confidence,
            modelUsed: "deterministic-demo",
            createdAt: receivedAt,
            isSynthetic: true,
            seedVersion: pendingReviewSeedVersion
        )
        context.insert(draft)
    }

    private static func loadBundledImage(named name: String) -> Data? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png") else {
            return nil
        }
        return try? Data(contentsOf: url)
    }

    private static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 8,
        minute: Int = 0
    ) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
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

    private static func uuid(prefix: String, suffix: Int) -> UUID {
        UUID(uuidString: String(format: "%@000000-0000-0000-0000-%012d", prefix, suffix))!
    }

    /// Evidence is Bahasa Indonesia (as field teams would send it); the UI copy
    /// derived from it remains English.
    private static let cp1ActivityFixtures: [FixtureActivity] = [
        .init(1, SeedData.palmID, .harvest, 2026, 5, 20, "Panen Blok D 1.420 kg TBS, brondolan ikut ditimbang.", "Field Coordinator", 1_420, "kg", confidence: .high),
        .init(2, SeedData.riceID, .observation, 2026, 5, 22, "Air petak timur cukup, tinggi tanaman rata-rata 24 cm.", "Field Reporter", confidence: .high),
        .init(3, SeedData.coffeeID, .harvest, 2026, 5, 24, "Petik merah kopi Blok C dapat 318 kg cherry.", "Farm Administrator", 318, "kg", confidence: .high),
        .init(4, SeedData.durianID, .trim, 2026, 5, 27, "Pangkas cabang mati di Blok A, 26 pohon selesai.", "Field Manager", 26, "trees", confidence: .medium),
        .init(5, SeedData.palmID, .sell, 2026, 5, 29, "TBS 1.420 kg dijual Rp2.360/kg, potongan angkut sudah masuk.", "Field Coordinator", 1_420, "kg", 2_360, 3_351_200, confidence: .high),
        .init(6, SeedData.riceID, .buyInput, 2026, 6, 1, "Beli urea 4 sak dan NPK 2 sak, total Rp1.920.000.", "Field Reporter", 6, "sacks", nil, 1_920_000, confidence: .high, imageName: "whatsapp-padi-input"),
        .init(7, SeedData.durianID, .observation, 2026, 6, 4, "Bunga Blok B mulai keluar, foto dari sisi jalan kebun.", "Field Manager", confidence: .medium, imageName: "whatsapp-durian-bunga"),
        .init(8, SeedData.coffeeID, .sell, 2026, 6, 6, "Jual green bean 185 kg ke koperasi, Rp72.500/kg, sudah lunas.", "Farm Administrator", 185, "kg", 72_500, 13_412_500, confidence: .high),
        .init(9, SeedData.palmID, .harvest, 2026, 6, 8, "Panen Blok E 1.610 kg TBS, 7 janjang mentah dikembalikan.", "Field Coordinator", 1_610, "kg", confidence: .medium),
        .init(10, SeedData.riceID, .fertilize, 2026, 6, 10, "Pemupukan petak F selesai, urea 3 sak dipakai.", "Field Reporter", 3, "sacks", confidence: .high),
        .init(11, SeedData.durianID, .spray, 2026, 6, 13, "Semprot jamur setelah hujan, campuran 16 liter untuk Blok A.", "Field Manager", 16, "liters", nil, 575_000, confidence: .medium),
        .init(12, SeedData.palmID, .sell, 2026, 6, 15, "TBS Blok E 1.610 kg, harga bersih Rp2.390/kg, pembayaran masuk.", "Field Coordinator", 1_610, "kg", 2_390, 3_847_900, confidence: .high),
        .init(13, SeedData.coffeeID, .harvest, 2026, 6, 18, "Petik merah hari ini 344 kg cherry; hujan mulai jam tiga.", "Farm Administrator", 344, "kg", confidence: .high),
        .init(14, SeedData.riceID, .observation, 2026, 6, 21, "Ada ulat di dua baris dekat saluran, belum luas.", "Field Reporter", confidence: .low),
        .init(15, SeedData.palmID, .fertilize, 2026, 6, 24, "Pupuk NPK Blok D, 38 sak selesai dibagi.", "Field Coordinator", 38, "sacks", nil, 11_780_000, confidence: .high),
        .init(16, SeedData.durianID, .observation, 2026, 6, 27, "Bunga lebih rapat, tapi ada bercak daun di 8 pohon Blok B.", "Field Manager", 8, "trees", confidence: .low),
        .init(17, SeedData.coffeeID, .sell, 2026, 6, 29, "Green bean 198 kg, harga Rp73.000/kg. Pembayaran belum masuk.", "Farm Administrator", 198, "kg", 73_000, 14_454_000, confidence: .medium, imageName: "whatsapp-kopi-sale"),
        .init(18, SeedData.palmID, .harvest, 2026, 7, 1, "Panen gabungan D/E 1.540 kg TBS.", "Field Coordinator", 1_540, "kg", confidence: .high),
        .init(19, SeedData.riceID, .spray, 2026, 7, 3, "Semprot ulat petak timur 12 tangki, kondisi sekarang terkendali.", "Field Reporter", 12, "tanks", nil, 430_000, confidence: .high),
        .init(20, SeedData.palmID, .sell, 2026, 7, 5, "TBS 1.540 kg x Rp2.380, potong angkut Rp150.000, dibayar tunai.", "Field Coordinator", 1_540, "kg", 2_380, 3_515_200, confidence: .high),
        .init(21, SeedData.coffeeID, .harvest, 2026, 7, 7, "Petik selektif 401 kg cherry dari Blok C.", "Farm Administrator", 401, "kg", confidence: .high),
        .init(22, SeedData.riceID, .fertilize, 2026, 7, 9, "Pemupukan susulan empat sak, semua petak selesai.", "Field Reporter", 4, "sacks", confidence: .high),
        .init(23, SeedData.durianID, .observation, 2026, 7, 11, "Bunga Blok A banyak rontok setelah hujan dua malam.", "Field Manager", confidence: .low),
        .init(24, SeedData.palmID, .harvest, 2026, 7, 13, "Panen Blok D/E 1.780 kg, mutu matang bagus.", "Field Coordinator", 1_780, "kg", confidence: .high),
        .init(25, SeedData.coffeeID, .sell, 2026, 7, 14, "Jual 210 kg green bean Rp73.000/kg; pembayaran masih tertunda.", "Farm Administrator", 210, "kg", 73_000, 15_330_000, confidence: .medium),
        .init(26, SeedData.riceID, .observation, 2026, 7, 16, "Padi rata dan hijau, air cukup; foto petak sore ini.", "Field Reporter", confidence: .high),
        .init(27, SeedData.palmID, .sell, 2026, 7, 17, "Jual 1.780 kg TBS harga Rp2.400/kg. Pembayaran belum diterima.", "Field Coordinator", 1_780, "kg", 2_400, 4_272_000, confidence: .medium),
        .init(28, SeedData.palmID, .observation, 2026, 7, 18, "Jalan angkut Blok E licin setelah hujan, truk masih bisa lewat.", "Field Coordinator", confidence: .high)
    ]

    /// Three owner decisions for the human-in-the-loop demo. Their source text
    /// remains verbatim Bahasa evidence while proposed fields stay editable.
    private static let pendingReviewFixtures: [PendingReviewFixture] = [
        .init(
            id: 1,
            cropID: SeedData.palmID,
            type: .harvest,
            evidenceKind: .image,
            year: 2026,
            month: 7,
            day: 18,
            hour: 6,
            minute: 42,
            sourceText: "Foto panen pagi Blok D/E: 1.840 kg TBS, mutu matang baik.",
            sender: "Field Coordinator",
            quantity: 1_840,
            unit: "kg",
            confidence: .medium
        ),
        .init(
            id: 2,
            cropID: SeedData.palmID,
            type: .sell,
            evidenceKind: .text,
            year: 2026,
            month: 7,
            day: 18,
            hour: 8,
            minute: 16,
            sourceText: "Jual 1,850 kg TBS @ Rp 2.350",
            sender: "Field Coordinator",
            proposedNotes: "Jual 1,850 kg TBS @ Rp 2.350 · payment pending",
            quantity: 1_850,
            unit: "kg",
            pricePerUnit: 2_350,
            totalValue: 4_347_500,
            confidence: .high
        ),
        .init(
            id: 3,
            cropID: SeedData.palmID,
            type: .buyInput,
            evidenceKind: .receipt,
            year: 2026,
            month: 7,
            day: 17,
            hour: 16,
            minute: 25,
            sourceText: "Nota pupuk: NPK 12 sak untuk Blok D/E, total Rp 3.840.000.",
            sender: "Input Supplier",
            quantity: 12,
            unit: "sacks",
            totalValue: 3_840_000,
            confidence: .medium
        )
    ]

    /// Assumed operating history for chart continuity. IDs, dates, quantities,
    /// prices, and text are fixed so reseeding always produces identical rows.
    private static let historicalActivityFixtures: [FixtureActivity] =
        palmHistory + coffeeHistory + riceHistory + durianHistory

    /// CP8's deterministic crop archetypes. Oil palm is a producing 60 ha estate;
    /// Durian is a two-year-old investment with costs and health evidence only.
    private static let cp8ActivityFixtures: [FixtureActivity] = {
        let months: [(Int, Int)] = [
            (2025, 6), (2025, 7), (2025, 8), (2025, 9), (2025, 10), (2025, 11), (2025, 12),
            (2026, 1), (2026, 2), (2026, 3), (2026, 4), (2026, 5), (2026, 6), (2026, 7)
        ]
        let palmTonnes = [42, 44, 46, 31, 26, 23, 28, 41, 43, 45, 44, 46, 43, 45]
        let palmPrice = 2_800
        var fixtures: [FixtureActivity] = []

        for index in months.indices {
            let (year, month) = months[index]
            let kilograms = palmTonnes[index] * 1_000
            let rainy = (9...12).contains(month)
            let rainNote = rainy ? " Hujan terus, pengangkutan lambat dan sebagian buah busuk." : " Mutu matang dan pengangkutan normal."
            fixtures.append(.init(
                2_000 + index * 10, SeedData.palmID, .harvest, year, month, 24,
                "[DATA DEMO SINTETIS CP8] Rekap panen sawit \(kilograms) kg TBS." + rainNote,
                "Field Coordinator", Double(kilograms), "kg", confidence: .high
            ))
            fixtures.append(.init(
                2_001 + index * 10, SeedData.palmID, .sell, year, month, 27,
                "[DATA DEMO SINTETIS CP8] Penjualan TBS \(kilograms) kg @ Rp\(palmPrice)/kg; pembayaran diterima.",
                "Field Coordinator", Double(kilograms), "kg", palmPrice, kilograms * palmPrice, confidence: .high
            ))
            fixtures.append(.init(
                2_002 + index * 10, SeedData.palmID, .buyInput, year, month, 10,
                "[DATA DEMO SINTETIS CP8] Biaya operasi sawit Rp300/kg: panen, angkut, semprot, pangkas, dan perawatan rutin.",
                "Field Coordinator", Double(kilograms), "kg", 300, kilograms * 300, confidence: .high
            ))
        }
        fixtures += [
            .init(2_150, SeedData.palmID, .fertilize, 2025, 8, 12, "[DATA DEMO SINTETIS CP8] Pupuk NPK + dolomit untuk seluruh pohon di 60 ha; putaran besar semester.", "Field Coordinator", 60, "ha", nil, 60_000_000, confidence: .high),
            .init(2_151, SeedData.palmID, .fertilize, 2026, 2, 12, "[DATA DEMO SINTETIS CP8] Pupuk NPK + dolomit untuk seluruh pohon di 60 ha; putaran besar semester.", "Field Coordinator", 60, "ha", nil, 60_000_000, confidence: .high),
            .init(2_153, SeedData.palmID, .buyInput, 2025, 11, 19, "[DATA DEMO SINTETIS CP8] Truk angkut rusak saat musim hujan; perbaikan gardan dan rem.", "Field Coordinator", 1, "repair", nil, 4_000_000, confidence: .high),
            .init(2_152, SeedData.palmID, .observation, 2026, 7, 18, "[DATA DEMO SINTETIS CP8] Pemeriksaan daun menunjukkan pemupukan putaran berikutnya diperlukan untuk kebun sawit 60 ha.", "Field Coordinator", confidence: .high, hour: 8, minute: 38)
        ]

        for index in months.indices {
            let (year, month) = months[index]
            fixtures.append(.init(
                2_300 + index * 10, SeedData.durianID, .fertilize, year, month, 5,
                "[DATA DEMO SINTETIS CP8] Pupuk bulanan dosis ringan untuk 320 pohon durian muda.",
                "Field Manager", 320, "trees", nil, 1_350_000 + (index % 3) * 150_000, confidence: .high
            ))
            fixtures.append(.init(
                2_301 + index * 10, SeedData.durianID, .spray, year, month, 17,
                "[DATA DEMO SINTETIS CP8] Fungisida dan pengendalian hama pohon muda.",
                "Field Manager", 320, "trees", nil, 825_000 + (index % 2) * 175_000, confidence: .high
            ))
            if index % 2 == 0 {
                fixtures.append(.init(
                    2_302 + index * 10, SeedData.durianID, .trim, year, month, 11,
                    "[DATA DEMO SINTETIS CP8] Pangkas bentuk dan ikat cabang utama pohon durian muda.",
                    "Field Manager", 320, "trees", nil, 1_650_000, confidence: .high
                ))
            }
        }
        fixtures += [
            .init(2_450, SeedData.durianID, .fertilize, 2025, 8, 7, "[DATA DEMO SINTETIS CP8] Putaran besar kompos + NPK untuk pertumbuhan tahun kedua.", "Field Manager", 320, "trees", nil, 4_800_000, confidence: .high),
            .init(2_451, SeedData.durianID, .observation, 2025, 9, 20, "[DATA DEMO SINTETIS CP8] 4 pohon mati di Blok B setelah akar membusuk; tandai untuk penggantian.", "Field Manager", 4, "trees lost", confidence: .high),
            .init(2_452, SeedData.durianID, .buyInput, 2025, 9, 24, "[DATA DEMO SINTETIS CP8] Beli bibit durian × 6 untuk mengganti pohon mati dan dua cadangan.", "Field Manager", 6, "trees", nil, 1_500_000, confidence: .high),
            .init(2_453, SeedData.durianID, .fertilize, 2026, 2, 7, "[DATA DEMO SINTETIS CP8] Putaran besar kompos + NPK untuk 320 pohon.", "Field Manager", 320, "trees", nil, 5_200_000, confidence: .high),
            .init(2_454, SeedData.durianID, .observation, 2026, 4, 21, "[DATA DEMO SINTETIS CP8] 2 pohon mati di Blok A karena jamur akar; perlu bibit pengganti.", "Field Manager", 2, "trees lost", confidence: .low),
            .init(2_455, SeedData.durianID, .buyInput, 2026, 4, 25, "[DATA DEMO SINTETIS CP8] Beli bibit durian × 2 untuk penggantian Blok A.", "Field Manager", 2, "trees", nil, 520_000, confidence: .high),
            .init(2_456, SeedData.durianID, .observation, 2026, 7, 18, "[DATA DEMO SINTETIS CP8] Pohon durian berumur 2 tahun, belum berbuah; pemangkasan selektif diperlukan untuk pembentukan tajuk.", "Field Manager", confidence: .high, hour: 8, minute: 36)
        ]
        return fixtures
    }()

    /// Six estate-scale, synthetic palm reconciliations make the 2026 YTD story
    /// representative of a 60 ha operation rather than a handful of sample truck
    /// tickets. Harvest and sale remain separate records; every total is quantity
    /// × realized price and is derived by FarmAnalytics like any other activity.
    private static let palmScaleFixtures: [FixtureActivity] = [
        .init(1_500, SeedData.palmID, .harvest, 2026, 1, 30, "[DATA DEMO SINTETIS] Rekap panen kebun sawit Januari 38.400 kg TBS dari area produktif 60 ha.", "Field Coordinator", 38_400, "kg", confidence: .high),
        .init(1_501, SeedData.palmID, .sell, 2026, 1, 31, "[DATA DEMO SINTETIS] Rekap penjualan Januari 38.400 kg TBS Rp2.340/kg; nilai asumsi sudah diterima.", "Field Coordinator", 38_400, "kg", 2_340, 89_856_000, confidence: .high),
        .init(1_502, SeedData.palmID, .harvest, 2026, 2, 27, "[DATA DEMO SINTETIS] Rekap panen kebun sawit Februari 40.200 kg TBS dari area produktif 60 ha.", "Field Coordinator", 40_200, "kg", confidence: .high),
        .init(1_503, SeedData.palmID, .sell, 2026, 2, 28, "[DATA DEMO SINTETIS] Rekap penjualan Februari 40.200 kg TBS Rp2.360/kg; nilai asumsi sudah diterima.", "Field Coordinator", 40_200, "kg", 2_360, 94_872_000, confidence: .high),
        .init(1_504, SeedData.palmID, .harvest, 2026, 3, 29, "[DATA DEMO SINTETIS] Rekap panen kebun sawit Maret 37.800 kg TBS dari area produktif 60 ha.", "Field Coordinator", 37_800, "kg", confidence: .high),
        .init(1_505, SeedData.palmID, .sell, 2026, 3, 31, "[DATA DEMO SINTETIS] Rekap penjualan Maret 37.800 kg TBS Rp2.350/kg; nilai asumsi sudah diterima.", "Field Coordinator", 37_800, "kg", 2_350, 88_830_000, confidence: .high),
        .init(1_506, SeedData.palmID, .harvest, 2026, 4, 28, "[DATA DEMO SINTETIS] Rekap panen kebun sawit April 39.600 kg TBS dari area produktif 60 ha.", "Field Coordinator", 39_600, "kg", confidence: .high),
        .init(1_507, SeedData.palmID, .sell, 2026, 4, 30, "[DATA DEMO SINTETIS] Rekap penjualan April 39.600 kg TBS Rp2.370/kg; nilai asumsi sudah diterima.", "Field Coordinator", 39_600, "kg", 2_370, 93_852_000, confidence: .high),
        .init(1_508, SeedData.palmID, .harvest, 2026, 5, 29, "[DATA DEMO SINTETIS] Rekap panen kebun sawit Mei 41.100 kg TBS dari area produktif 60 ha.", "Field Coordinator", 41_100, "kg", confidence: .high),
        .init(1_509, SeedData.palmID, .sell, 2026, 5, 31, "[DATA DEMO SINTETIS] Rekap penjualan Mei 41.100 kg TBS Rp2.380/kg; nilai asumsi sudah diterima.", "Field Coordinator", 41_100, "kg", 2_380, 97_818_000, confidence: .high),
        .init(1_510, SeedData.palmID, .harvest, 2026, 6, 28, "[DATA DEMO SINTETIS] Rekap panen kebun sawit Juni 40.500 kg TBS dari area produktif 60 ha.", "Field Coordinator", 40_500, "kg", confidence: .high),
        .init(1_511, SeedData.palmID, .sell, 2026, 6, 30, "[DATA DEMO SINTETIS] Rekap penjualan Juni 40.500 kg TBS Rp2.390/kg; nilai asumsi sudah diterima.", "Field Coordinator", 40_500, "kg", 2_390, 96_795_000, confidence: .high)
    ]

    /// Explicit synthetic agronomy checks drive two explainable owner actions.
    /// RulesEngine reads the source-backed markers; the UI never invents a task.
    private static let operationalAttentionFixtures: [FixtureActivity] = [
        .init(
            1_600, SeedData.palmID, .observation, 2026, 7, 18,
            "[DATA DEMO SINTETIS] Pemeriksaan daun dan produksi menunjukkan pemupukan putaran berikutnya diperlukan untuk kebun sawit 60 ha.",
            "Field Coordinator", confidence: .high, hour: 8, minute: 38
        ),
        .init(
            1_601, SeedData.durianID, .observation, 2026, 7, 18,
            "[DATA DEMO SINTETIS] Setelah bunga rontok dan bercak daun, pemangkasan selektif diperlukan sebelum pembentukan buah durian.",
            "Field Manager", confidence: .high, hour: 8, minute: 36
        )
    ]

    private static let palmHistory: [FixtureActivity] = {
        let cycles: [(Int, Int, Int, Int, Int)] = [
            (2025, 6, 3, 1_420, 2_260), (2025, 6, 17, 1_510, 2_280),
            (2025, 7, 1, 1_480, 2_290), (2025, 7, 15, 1_570, 2_310),
            (2025, 7, 29, 1_510, 2_320), (2025, 8, 12, 1_600, 2_300),
            (2025, 8, 26, 1_520, 2_290), (2025, 9, 9, 1_440, 2_280),
            (2025, 9, 23, 1_540, 2_260), (2025, 10, 7, 1_370, 2_240),
            (2025, 10, 21, 1_490, 2_250), (2025, 11, 4, 1_320, 2_230),
            (2025, 11, 18, 1_430, 2_260), (2025, 12, 2, 1_390, 2_290),
            (2025, 12, 16, 1_510, 2_310), (2025, 12, 30, 1_450, 2_320),
            (2026, 1, 13, 1_560, 2_340), (2026, 1, 27, 1_500, 2_350),
            (2026, 2, 10, 1_620, 2_370), (2026, 2, 24, 1_540, 2_360),
            (2026, 3, 10, 1_650, 2_380), (2026, 3, 24, 1_480, 2_340),
            (2026, 4, 7, 1_590, 2_360), (2026, 4, 21, 1_520, 2_370),
            (2026, 5, 5, 1_610, 2_380)
        ]
        var fixtures: [FixtureActivity] = []
        for (index, cycle) in cycles.enumerated() {
            let (year, month, day, kilograms, price) = cycle
            let harvestID = 1_000 + index * 2
            fixtures.append(.init(
                harvestID, SeedData.palmID, .harvest, year, month, day,
                "[DATA DEMO SINTETIS] Panen rutin Blok D/E \(kilograms) kg TBS; angka asumsi untuk tren.",
                "Field Coordinator", Double(kilograms), "kg", confidence: .high
            ))
            let saleDate = date(year, month, day).addingTimeInterval(2 * 24 * 60 * 60)
            let saleComponents = jakartaCalendar.dateComponents([.year, .month, .day], from: saleDate)
            fixtures.append(.init(
                harvestID + 1, SeedData.palmID, .sell,
                saleComponents.year!, saleComponents.month!, saleComponents.day!,
                "[DATA DEMO SINTETIS] Jual \(kilograms) kg TBS Rp\(price)/kg; nilai asumsi sudah diterima.",
                "Field Coordinator", Double(kilograms), "kg", price, kilograms * price,
                confidence: .high
            ))
        }
        fixtures += [
            .init(1_100, SeedData.palmID, .fertilize, 2025, 6, 8, "[DATA DEMO SINTETIS] Pemupukan NPK Blok D/E, asumsi biaya Rp10.800.000.", "Field Coordinator", 36, "sacks", nil, 10_800_000, confidence: .high),
            .init(1_101, SeedData.palmID, .trim, 2025, 9, 13, "[DATA DEMO SINTETIS] Perawatan piringan dan pelepah Blok D/E.", "Field Coordinator", nil, nil, nil, 1_400_000, confidence: .high),
            .init(1_102, SeedData.palmID, .spray, 2025, 10, 11, "[DATA DEMO SINTETIS] Pengendalian gulma setelah hujan.", "Field Coordinator", 22, "liters", nil, 750_000, confidence: .high),
            .init(1_103, SeedData.palmID, .fertilize, 2025, 12, 8, "[DATA DEMO SINTETIS] Pemupukan semester Blok D/E, biaya asumsi.", "Field Coordinator", 37, "sacks", nil, 11_200_000, confidence: .high),
            .init(1_104, SeedData.palmID, .fertilize, 2026, 3, 15, "[DATA DEMO SINTETIS] Aplikasi pupuk majemuk Blok D/E, biaya asumsi.", "Field Coordinator", 38, "sacks", nil, 11_600_000, confidence: .high),
            .init(1_105, SeedData.palmID, .trim, 2026, 5, 10, "[DATA DEMO SINTETIS] Tunas pelepah dan bersihkan jalan panen.", "Field Coordinator", nil, nil, nil, 1_250_000, confidence: .high)
        ]
        return fixtures
    }()

    private static let coffeeHistory: [FixtureActivity] = [
        .init(1_200, SeedData.coffeeID, .harvest, 2025, 6, 5, "[DATA DEMO SINTETIS] Petik merah awal musim 270 kg cherry.", "Farm Administrator", 270, "kg", confidence: .high),
        .init(1_201, SeedData.coffeeID, .sell, 2025, 6, 9, "[DATA DEMO SINTETIS] Jual 150 kg green bean Rp70.000/kg.", "Farm Administrator", 150, "kg", 70_000, 10_500_000, confidence: .high),
        .init(1_202, SeedData.coffeeID, .harvest, 2025, 6, 18, "[DATA DEMO SINTETIS] Petik merah 350 kg cherry.", "Farm Administrator", 350, "kg", confidence: .high),
        .init(1_203, SeedData.coffeeID, .sell, 2025, 6, 24, "[DATA DEMO SINTETIS] Jual 190 kg green bean Rp70.500/kg.", "Farm Administrator", 190, "kg", 70_500, 13_395_000, confidence: .high),
        .init(1_204, SeedData.coffeeID, .harvest, 2025, 7, 3, "[DATA DEMO SINTETIS] Puncak petik merah 410 kg cherry.", "Farm Administrator", 410, "kg", confidence: .high),
        .init(1_205, SeedData.coffeeID, .sell, 2025, 7, 9, "[DATA DEMO SINTETIS] Jual 225 kg green bean Rp71.500/kg.", "Farm Administrator", 225, "kg", 71_500, 16_087_500, confidence: .high),
        .init(1_206, SeedData.coffeeID, .harvest, 2025, 7, 20, "[DATA DEMO SINTETIS] Puncak petik kedua 440 kg cherry.", "Farm Administrator", 440, "kg", confidence: .high),
        .init(1_207, SeedData.coffeeID, .sell, 2025, 7, 26, "[DATA DEMO SINTETIS] Jual 240 kg green bean Rp72.000/kg.", "Farm Administrator", 240, "kg", 72_000, 17_280_000, confidence: .high),
        .init(1_208, SeedData.coffeeID, .harvest, 2025, 8, 6, "[DATA DEMO SINTETIS] Petik akhir musim 330 kg cherry.", "Farm Administrator", 330, "kg", confidence: .high),
        .init(1_209, SeedData.coffeeID, .sell, 2025, 8, 12, "[DATA DEMO SINTETIS] Jual 180 kg green bean Rp72.000/kg.", "Farm Administrator", 180, "kg", 72_000, 12_960_000, confidence: .high),
        .init(1_210, SeedData.coffeeID, .fertilize, 2025, 9, 18, "[DATA DEMO SINTETIS] Pupuk pascapanen kopi Blok C.", "Farm Administrator", 8, "sacks", nil, 2_400_000, confidence: .high),
        .init(1_211, SeedData.coffeeID, .trim, 2025, 11, 6, "[DATA DEMO SINTETIS] Pangkas produksi dan sanitasi kebun kopi.", "Farm Administrator", nil, nil, nil, 1_100_000, confidence: .high),
        .init(1_212, SeedData.coffeeID, .fertilize, 2026, 2, 17, "[DATA DEMO SINTETIS] Pupuk pembungaan kopi Blok C.", "Farm Administrator", 8, "sacks", nil, 2_550_000, confidence: .high),
        .init(1_213, SeedData.coffeeID, .spray, 2026, 4, 9, "[DATA DEMO SINTETIS] Kendali penggerek buah menjelang panen.", "Farm Administrator", 12, "liters", nil, 620_000, confidence: .high)
    ]

    private static let riceHistory: [FixtureActivity] = [
        .init(1_300, SeedData.riceID, .buyInput, 2025, 6, 2, "[DATA DEMO SINTETIS] Benih, pupuk dasar, dan olah lahan musim pertama.", "Field Reporter", nil, nil, nil, 2_400_000, confidence: .high),
        .init(1_301, SeedData.riceID, .fertilize, 2025, 7, 8, "[DATA DEMO SINTETIS] Pemupukan susulan padi petak F.", "Field Reporter", 5, "sacks", nil, 1_400_000, confidence: .high),
        .init(1_302, SeedData.riceID, .spray, 2025, 8, 3, "[DATA DEMO SINTETIS] Pengendalian wereng petak barat.", "Field Reporter", 10, "tanks", nil, 450_000, confidence: .high),
        .init(1_303, SeedData.riceID, .harvest, 2025, 9, 16, "[DATA DEMO SINTETIS] Panen musim pertama 12.600 kg gabah kering panen.", "Field Reporter", 12_600, "kg", confidence: .high),
        .init(1_304, SeedData.riceID, .sell, 2025, 9, 22, "[DATA DEMO SINTETIS] Jual 12.250 kg gabah Rp6.200/kg.", "Field Reporter", 12_250, "kg", 6_200, 75_950_000, confidence: .high),
        .init(1_305, SeedData.riceID, .buyInput, 2025, 11, 4, "[DATA DEMO SINTETIS] Benih dan olah lahan musim kedua.", "Field Reporter", nil, nil, nil, 2_500_000, confidence: .high),
        .init(1_306, SeedData.riceID, .fertilize, 2025, 12, 12, "[DATA DEMO SINTETIS] Pemupukan susulan musim kedua.", "Field Reporter", 5, "sacks", nil, 1_500_000, confidence: .high),
        .init(1_307, SeedData.riceID, .spray, 2026, 1, 14, "[DATA DEMO SINTETIS] Pengendalian hama menjelang bunting.", "Field Reporter", 11, "tanks", nil, 480_000, confidence: .high),
        .init(1_308, SeedData.riceID, .harvest, 2026, 2, 24, "[DATA DEMO SINTETIS] Panen musim kedua 11.950 kg gabah kering panen.", "Field Reporter", 11_950, "kg", confidence: .high),
        .init(1_309, SeedData.riceID, .sell, 2026, 3, 1, "[DATA DEMO SINTETIS] Jual 11.600 kg gabah Rp6.300/kg.", "Field Reporter", 11_600, "kg", 6_300, 73_080_000, confidence: .high),
        .init(1_310, SeedData.riceID, .buyInput, 2026, 4, 6, "[DATA DEMO SINTETIS] Benih dan olah lahan musim ketiga.", "Field Reporter", nil, nil, nil, 2_650_000, confidence: .high),
        .init(1_311, SeedData.riceID, .fertilize, 2026, 5, 12, "[DATA DEMO SINTETIS] Pemupukan susulan musim ketiga.", "Field Reporter", 6, "sacks", nil, 1_700_000, confidence: .high)
    ]

    private static let durianHistory: [FixtureActivity] = [
        .init(1_400, SeedData.durianID, .observation, 2025, 6, 20, "[DATA DEMO SINTETIS] Bunga durian mulai keluar merata di Blok A.", "Field Manager", confidence: .high),
        .init(1_401, SeedData.durianID, .spray, 2025, 7, 4, "[DATA DEMO SINTETIS] Perlindungan bunga setelah hujan.", "Field Manager", 18, "liters", nil, 700_000, confidence: .high),
        .init(1_402, SeedData.durianID, .observation, 2025, 9, 2, "[DATA DEMO SINTETIS] Buah muda bertahan baik di sebagian besar pohon.", "Field Manager", confidence: .high),
        .init(1_403, SeedData.durianID, .harvest, 2025, 10, 19, "[DATA DEMO SINTETIS] Panen durian gelombang pertama 3.200 kg.", "Field Manager", 3_200, "kg", confidence: .high),
        .init(1_404, SeedData.durianID, .sell, 2025, 10, 21, "[DATA DEMO SINTETIS] Jual 2.900 kg durian Rp42.000/kg.", "Field Manager", 2_900, "kg", 42_000, 121_800_000, confidence: .high),
        .init(1_405, SeedData.durianID, .harvest, 2025, 11, 16, "[DATA DEMO SINTETIS] Panen durian gelombang kedua 2.600 kg.", "Field Manager", 2_600, "kg", confidence: .high),
        .init(1_406, SeedData.durianID, .sell, 2025, 11, 18, "[DATA DEMO SINTETIS] Jual 2.380 kg durian Rp45.000/kg.", "Field Manager", 2_380, "kg", 45_000, 107_100_000, confidence: .high),
        .init(1_407, SeedData.durianID, .trim, 2025, 12, 20, "[DATA DEMO SINTETIS] Pangkas pascapanen dan sanitasi 320 pohon.", "Field Manager", 320, "trees", nil, 1_800_000, confidence: .high),
        .init(1_408, SeedData.durianID, .fertilize, 2026, 1, 22, "[DATA DEMO SINTETIS] Pemupukan pemulihan dan pembungaan durian.", "Field Manager", nil, nil, nil, 4_200_000, confidence: .high),
        .init(1_409, SeedData.durianID, .spray, 2026, 3, 19, "[DATA DEMO SINTETIS] Pengendalian jamur sebelum musim bunga.", "Field Manager", 16, "liters", nil, 650_000, confidence: .high),
        .init(1_410, SeedData.durianID, .observation, 2026, 5, 15, "[DATA DEMO SINTETIS] Tunas bunga mulai terlihat di Blok B.", "Field Manager", confidence: .high)
    ]

    private static var jakartaCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar
    }
}

private struct PendingReviewFixture {
    let id: Int
    let cropID: UUID
    let type: ActivityType
    let evidenceKind: EvidenceKind
    let year: Int
    let month: Int
    let day: Int
    let hour: Int
    let minute: Int
    let sourceText: String
    let sender: String
    var proposedNotes: String? = nil
    var quantity: Double? = nil
    var unit: String? = nil
    var pricePerUnit: Int? = nil
    var totalValue: Int? = nil
    let confidence: ExtractionConfidence
}

private struct FixtureActivity {
    let id: Int
    let cropID: UUID
    let type: ActivityType
    let year: Int
    let month: Int
    let day: Int
    let hour: Int
    let minute: Int
    let sourceText: String
    let sender: String
    let quantity: Double?
    let unit: String?
    let pricePerUnit: Int?
    let totalValue: Int?
    let confidence: ExtractionConfidence
    let imageName: String?

    init(
        _ id: Int,
        _ cropID: UUID,
        _ type: ActivityType,
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ sourceText: String,
        _ sender: String,
        _ quantity: Double? = nil,
        _ unit: String? = nil,
        _ pricePerUnit: Int? = nil,
        _ totalValue: Int? = nil,
        confidence: ExtractionConfidence,
        imageName: String? = nil,
        hour: Int = 8,
        minute: Int = 0
    ) {
        self.id = id
        self.cropID = cropID
        self.type = type
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
        self.sourceText = sourceText
        self.sender = sender
        self.quantity = quantity
        self.unit = unit
        self.pricePerUnit = pricePerUnit
        self.totalValue = totalValue
        self.confidence = confidence
        self.imageName = imageName
    }
}

enum CP1FixtureError: LocalizedError {
    case missingFarm
    case missingCrop(UUID)

    var errorDescription: String? {
        switch self {
        case .missingFarm:
            "CP1 fixtures require the seeded Demo Region farm."
        case .missingCrop(let id):
            "CP1 fixtures require crop \(id.uuidString)."
        }
    }
}
