import Foundation
import SwiftData

enum CropType: String, Codable, CaseIterable, Sendable {
    case durian
    case kopi
    case sawit
    case padi
}

enum CropStage: String, Codable, CaseIterable, Sendable {
    case preparation
    case growing
    case flowering
    case fruiting
    case harvest
    case offSeason
}

enum ActivityType: String, Codable, CaseIterable, Sendable {
    case sell
    case fertilize
    case harvest
    case spray
    case trim
    case buyInput
    case transferMoney
    case observation
}

enum EvidenceKind: String, Codable, CaseIterable, Sendable {
    case text
    case image
    case screenshot
    case receipt
}

enum CaptureChannel: String, Codable, CaseIterable, Sendable {
    case app
    case shareExtension
}

enum ExtractionConfidence: String, Codable, CaseIterable, Sendable {
    case high
    case medium
    case low
    case manual
}

enum DraftStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case confirmed
    case discarded
}

@Model
final class Farm {
    @Attribute(.unique) var id: UUID
    var name: String
    var location: String
    var isSynthetic: Bool
    var seedVersion: String?
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \Crop.farm) var crops: [Crop] = []
    @Relationship(deleteRule: .cascade, inverse: \Activity.farm) var activities: [Activity] = []

    init(
        id: UUID = UUID(),
        name: String,
        location: String,
        isSynthetic: Bool = false,
        seedVersion: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.location = location
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
        self.createdAt = createdAt
    }
}

@Model
final class Crop {
    @Attribute(.unique) var id: UUID
    var farmID: UUID
    var name: String
    var type: CropType
    var areaHa: Double?
    var treeCount: Int?
    var currentStage: CropStage
    var blockLabel: String
    var estimatedHarvestDate: Date?
    var isSynthetic: Bool
    var seedVersion: String?
    var createdAt: Date
    var farm: Farm?
    @Relationship(deleteRule: .nullify, inverse: \Activity.crop) var activities: [Activity] = []

    init(
        id: UUID = UUID(),
        farm: Farm,
        name: String,
        type: CropType,
        areaHa: Double? = nil,
        treeCount: Int? = nil,
        currentStage: CropStage,
        blockLabel: String,
        estimatedHarvestDate: Date? = nil,
        isSynthetic: Bool = false,
        seedVersion: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.farmID = farm.id
        self.name = name
        self.type = type
        self.areaHa = areaHa
        self.treeCount = treeCount
        self.currentStage = currentStage
        self.blockLabel = blockLabel
        self.estimatedHarvestDate = estimatedHarvestDate
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
        self.createdAt = createdAt
        self.farm = farm
    }
}

/// Original field input. There is intentionally no mutation API after initialization.
@Model
final class SourceEvidence {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var kind: EvidenceKind
    private(set) var channel: CaptureChannel
    private(set) var rawText: String?
    @Attribute(.externalStorage) private(set) var imageData: Data?
    private(set) var sender: String?
    private(set) var capturedAt: Date
    private(set) var receivedAt: Date
    private(set) var contentFingerprint: String
    private(set) var isSynthetic: Bool
    private(set) var seedVersion: String?
    @Relationship(deleteRule: .cascade, inverse: \ExtractionDraft.evidence)
    private(set) var drafts: [ExtractionDraft] = []
    @Relationship(deleteRule: .nullify, inverse: \Activity.evidence)
    private(set) var activities: [Activity] = []

    init(
        id: UUID = UUID(),
        kind: EvidenceKind,
        channel: CaptureChannel,
        rawText: String? = nil,
        imageData: Data? = nil,
        sender: String? = nil,
        capturedAt: Date,
        receivedAt: Date,
        contentFingerprint: String,
        isSynthetic: Bool = false,
        seedVersion: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.channel = channel
        self.rawText = rawText
        self.imageData = imageData
        self.sender = sender
        self.capturedAt = capturedAt
        self.receivedAt = receivedAt
        self.contentFingerprint = contentFingerprint
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
    }
}

@Model
final class ExtractionDraft {
    @Attribute(.unique) var id: UUID
    var evidenceID: UUID
    var status: DraftStatus
    var proposedFarmID: UUID?
    var proposedCropID: UUID?
    var proposedActivityType: ActivityType?
    var proposedDate: Date?
    var proposedQuantity: Double?
    var proposedUnit: String?
    var proposedPricePerUnit: Int?
    var proposedTotalValue: Int?
    var proposedNotes: String?
    var confidence: ExtractionConfidence
    var modelUsed: String?
    var wasEditedByUser: Bool
    var failureMessage: String?
    var confirmedActivityID: UUID?
    var createdAt: Date
    var confirmedAt: Date?
    var isSynthetic: Bool
    var seedVersion: String?
    var evidence: SourceEvidence?
    @Relationship(deleteRule: .nullify, inverse: \Activity.draft)
    var confirmedActivity: Activity?

    init(
        id: UUID = UUID(),
        evidence: SourceEvidence,
        status: DraftStatus = .pending,
        proposedFarmID: UUID? = nil,
        proposedCropID: UUID? = nil,
        proposedActivityType: ActivityType? = nil,
        proposedDate: Date? = nil,
        proposedQuantity: Double? = nil,
        proposedUnit: String? = nil,
        proposedPricePerUnit: Int? = nil,
        proposedTotalValue: Int? = nil,
        proposedNotes: String? = nil,
        confidence: ExtractionConfidence,
        modelUsed: String? = nil,
        wasEditedByUser: Bool = false,
        failureMessage: String? = nil,
        createdAt: Date = Date(),
        isSynthetic: Bool = false,
        seedVersion: String? = nil
    ) {
        self.id = id
        self.evidenceID = evidence.id
        self.status = status
        self.proposedFarmID = proposedFarmID
        self.proposedCropID = proposedCropID
        self.proposedActivityType = proposedActivityType
        self.proposedDate = proposedDate
        self.proposedQuantity = proposedQuantity
        self.proposedUnit = proposedUnit
        self.proposedPricePerUnit = proposedPricePerUnit
        self.proposedTotalValue = proposedTotalValue
        self.proposedNotes = proposedNotes
        self.confidence = confidence
        self.modelUsed = modelUsed
        self.wasEditedByUser = wasEditedByUser
        self.failureMessage = failureMessage
        self.confirmedActivityID = nil
        self.createdAt = createdAt
        self.confirmedAt = nil
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
        self.evidence = evidence
        self.confirmedActivity = nil
    }

    /// Extraction failures remain visible and reviewable; they never become Activity rows.
    static func manualFallback(
        id: UUID = UUID(),
        evidence: SourceEvidence,
        failureMessage: String,
        createdAt: Date = Date(),
        isSynthetic: Bool = false,
        seedVersion: String? = nil
    ) -> ExtractionDraft {
        ExtractionDraft(
            id: id,
            evidence: evidence,
            status: .pending,
            confidence: .manual,
            failureMessage: failureMessage,
            createdAt: createdAt,
            isSynthetic: isSynthetic,
            seedVersion: seedVersion
        )
    }
}

@Model
final class Activity {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var farmID: UUID
    private(set) var cropID: UUID?
    private(set) var activityType: ActivityType
    private(set) var date: Date
    private(set) var quantity: Double?
    private(set) var unit: String?
    private(set) var pricePerUnit: Int?
    private(set) var totalValue: Int?
    private(set) var notes: String?
    private(set) var evidenceID: UUID
    @Attribute(.unique) private(set) var confirmedDraftID: UUID
    private(set) var confidence: ExtractionConfidence
    private(set) var modelUsed: String?
    private(set) var wasEditedByUser: Bool
    private(set) var createdAt: Date
    private(set) var isSynthetic: Bool
    private(set) var seedVersion: String?
    private(set) var farm: Farm?
    private(set) var crop: Crop?
    private(set) var evidence: SourceEvidence?
    private(set) var draft: ExtractionDraft?

    private init(
        id: UUID = UUID(),
        confirming draft: ExtractionDraft,
        farm: Farm,
        crop: Crop?,
        evidence: SourceEvidence,
        confirmedAt: Date
    ) {
        self.id = id
        self.farmID = draft.proposedFarmID!
        self.cropID = draft.proposedCropID
        self.activityType = draft.proposedActivityType!
        self.date = draft.proposedDate!
        self.quantity = draft.proposedQuantity
        self.unit = draft.proposedUnit
        self.pricePerUnit = draft.proposedPricePerUnit
        self.totalValue = draft.proposedTotalValue
        self.notes = draft.proposedNotes
        self.evidenceID = draft.evidenceID
        self.confirmedDraftID = draft.id
        self.confidence = draft.confidence
        self.modelUsed = draft.modelUsed
        self.wasEditedByUser = draft.wasEditedByUser
        self.createdAt = confirmedAt
        self.isSynthetic = draft.isSynthetic
        self.seedVersion = draft.seedVersion
        self.farm = farm
        self.crop = crop
        self.evidence = evidence
        self.draft = draft
    }

    /// The only Activity creation path. A second confirmation returns the first Activity.
    @MainActor
    static func confirm(
        draft: ExtractionDraft,
        in context: ModelContext,
        activityID: UUID = UUID(),
        confirmedAt: Date = Date(),
        saveChanges: Bool = true
    ) throws -> Activity {
        if let existing = draft.confirmedActivity {
            return existing
        }
        if let existingID = draft.confirmedActivityID {
            let descriptor = FetchDescriptor<Activity>(
                predicate: #Predicate<Activity> { activity in
                    activity.id == existingID
                }
            )
            guard let existing = try context.fetch(descriptor).first else {
                throw ConfirmationError.confirmedActivityMissing
            }
            return existing
        }

        guard draft.status == .pending else {
            throw ConfirmationError.draftNotPending
        }
        guard draft.proposedFarmID != nil else {
            throw ConfirmationError.needsInput("farm")
        }
        guard draft.proposedActivityType != nil else {
            throw ConfirmationError.needsInput("activity")
        }
        guard draft.proposedDate != nil else {
            throw ConfirmationError.needsInput("date")
        }
        guard let evidence = draft.evidence else {
            throw ConfirmationError.sourceEvidenceMissing
        }

        let proposedFarmID = draft.proposedFarmID!
        let farmDescriptor = FetchDescriptor<Farm>(
            predicate: #Predicate<Farm> { farm in
                farm.id == proposedFarmID
            }
        )
        guard let farm = try context.fetch(farmDescriptor).first else {
            throw ConfirmationError.destinationMissing("farm")
        }

        var crop: Crop?
        if let proposedCropID = draft.proposedCropID {
            let cropDescriptor = FetchDescriptor<Crop>(
                predicate: #Predicate<Crop> { crop in
                    crop.id == proposedCropID
                }
            )
            guard let fetchedCrop = try context.fetch(cropDescriptor).first else {
                throw ConfirmationError.destinationMissing("crop")
            }
            crop = fetchedCrop
        }

        let activity = Activity(
            id: activityID,
            confirming: draft,
            farm: farm,
            crop: crop,
            evidence: evidence,
            confirmedAt: confirmedAt
        )
        context.insert(activity)
        draft.confirmedActivityID = activity.id
        draft.confirmedActivity = activity
        draft.confirmedAt = confirmedAt
        draft.status = .confirmed

        if saveChanges {
            do {
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
        }
        return activity
    }
}

enum ConfirmationError: LocalizedError, Equatable {
    case draftNotPending
    case confirmedActivityMissing
    case needsInput(String)
    case sourceEvidenceMissing
    case destinationMissing(String)

    var errorDescription: String? {
        switch self {
        case .draftNotPending:
            "Only a pending proposal can be confirmed."
        case .confirmedActivityMissing:
            "The proposal points to a confirmed activity that cannot be found."
        case .needsInput(let field):
            "The proposal needs input for \(field) before confirmation."
        case .sourceEvidenceMissing:
            "The proposal has no source evidence and cannot be confirmed."
        case .destinationMissing(let kind):
            "The proposal points to a \(kind) that cannot be found."
        }
    }
}

enum SekebunSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Farm.self, Crop.self, SourceEvidence.self, ExtractionDraft.self, Activity.self]
    }
}
