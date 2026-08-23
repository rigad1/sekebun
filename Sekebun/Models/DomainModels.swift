import Foundation
import SwiftData

enum CropType: String, Codable, CaseIterable, Sendable {
    case durian
    case kopi
    case sawit
    case padi

    /// The crops exposed by the live beta, in product-priority order.
    /// Legacy cases remain decodable for existing SwiftData stores.
    static let supportedBetaCases: [CropType] = [.sawit, .durian]

    var isSupportedInBeta: Bool {
        Self.supportedBetaCases.contains(self)
    }

    /// Stable product order for routing, fixtures, and active beta UI.
    /// Legacy cases sort last but remain readable from existing stores.
    var presentationOrder: Int {
        switch self {
        case .sawit: 0
        case .durian: 1
        case .kopi: 2
        case .padi: 3
        }
    }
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
    /// Land work. Both carry `quantity` in hectares and an optional block, and both
    /// are folded into land state rather than stored as a mutable block status.
    case clearLand
    case plant

    /// Types whose quantity is an area in hectares rather than a yield or input volume.
    var measuresLandArea: Bool {
        switch self {
        case .clearLand, .plant: true
        default: false
        }
    }
}

/// What a cost was *for*. Optional and carried as a raw string, so a value written
/// by a later build stays readable and simply reports as uncategorised here.
///
/// Fixed for the beta. Extending the list is a migration, not a redesign, and an
/// owner-extendable set would make two farms' cost breakdowns incomparable.
enum CostCategory: String, Codable, CaseIterable, Sendable {
    case fertilizer
    case labor
    case treatment
    case fuel
    case equipment
    case transport
    case misc

    var displayName: String {
        switch self {
        case .fertilizer: "Fertilizer"
        case .labor: "Labor"
        case .treatment: "Treatment"
        case .fuel: "Fuel"
        case .equipment: "Equipment"
        case .transport: "Transport"
        case .misc: "Other"
        }
    }

    /// A best-effort category for a cost the extractor did not classify. Never used
    /// to overwrite a stated category — only to fill a blank, and marked inferred.
    static func inferred(from type: ActivityType, notes: String?) -> CostCategory? {
        let text = (notes ?? "").lowercased()
        if ["solar", "bbm", "bensin", "diesel", "fuel"].contains(where: text.contains) { return .fuel }
        if ["angkut", "transport", "ongkos kirim", "freight"].contains(where: text.contains) { return .transport }
        if ["upah", "buruh", "tenaga kerja", "labor", "labour", "wage"].contains(where: text.contains) { return .labor }
        if ["pupuk", "fertilizer", "urea", "npk"].contains(where: text.contains) { return .fertilizer }
        if ["racun", "pestisida", "fungisida", "treatment", "obat"].contains(where: text.contains) { return .treatment }
        if ["alat", "mesin", "equipment", "chainsaw", "excavator"].contains(where: text.contains) { return .equipment }

        switch type {
        case .fertilize: return .fertilizer
        case .spray: return .treatment
        case .trim, .clearLand, .plant: return .labor
        default: return nil
        }
    }
}

/// What an observation was *about*. Powers the pest watch and the seasonality strip.
///
/// Rain is a category here rather than an external data feed on purpose: until real
/// rainfall evidence exists, "months it rained so much we barely irrigated" is an
/// observation the farm made, and it stays labelled as one.
enum ObservationCategory: String, Codable, CaseIterable, Sendable {
    case pest
    case disease
    case rain
    case growth
    case irrigation
    case general

    var displayName: String {
        switch self {
        case .pest: "Pest"
        case .disease: "Disease"
        case .rain: "Rain"
        case .growth: "Growth"
        case .irrigation: "Irrigation"
        case .general: "General"
        }
    }

    /// The two categories the pest watch follows: something is wrong and someone
    /// should look again.
    static let watched: [ObservationCategory] = [.pest, .disease]

    var isWatched: Bool { Self.watched.contains(self) }

    static func inferred(from notes: String?) -> ObservationCategory? {
        let text = (notes ?? "").lowercased()
        if ["ulat", "hama", "kumbang", "tikus", "worm", "pest", "caterpillar", "beetle"]
            .contains(where: text.contains) { return .pest }
        if ["busuk", "jamur", "bercak", "penyakit", "layu", "disease", "rot", "blight", "fungus"]
            .contains(where: text.contains) { return .disease }
        if ["hujan", "banjir", "rain", "flood"].contains(where: text.contains) { return .rain }
        if ["siram", "irigasi", "irrigation", "watering"].contains(where: text.contains) { return .irrigation }
        if ["tumbuh", "bunga", "pucuk", "growth", "flower"].contains(where: text.contains) { return .growth }
        return nil
    }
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

/// Payment is an optional, sale-specific confirmation state. Keeping the field
/// optional makes it additive for existing stores: older sales remain readable
/// as "Payment not recorded" until their owner reviews them again.
enum PaymentState: String, Codable, CaseIterable, Sendable {
    case unpaid
    case partiallyPaid
    case paid

    var displayName: String {
        switch self {
        case .unpaid: "Unpaid"
        case .partiallyPaid: "Partially paid"
        case .paid: "Paid"
        }
    }

    /// A proposal may carry a directly observed payment phrase without
    /// changing the immutable source wording.
    static func inferred(from text: String) -> PaymentState? {
        let normalized = text
            .lowercased()
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")

        if [
            "belum masuk",
            "belum diterima",
            "belum dibayar",
            "belum terbayar",
            "masih tertunda",
            "payment pending",
            "not received",
            "not paid",
            "unpaid",
            "pending"
        ].contains(where: normalized.contains) {
            return .unpaid
        }
        if ["sebagian", "partially paid", "partial"].contains(where: normalized.contains) {
            return .partiallyPaid
        }
        if [
            "pembayaran masuk",
            "pembayaran diterima",
            "dibayar",
            "diterima",
            "payment received",
            "paid",
            "received",
            "cash"
        ].contains(where: normalized.contains) {
            return .paid
        }
        return nil
    }
}

enum DraftStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case confirmed
    case discarded
    case failed
    case duplicate
    case filed
}

/// An immutable extraction record. Current draft fields can be corrected by the
/// owner, but this snapshot keeps the original proposal and its provenance.
struct ProposalProvenanceSnapshot: Codable, Sendable, Equatable {
    let version: Int
    let extractionMode: String
    let model: String
    let createdAt: Date
    let observedFields: [String]
    let inferredFields: [String]
    let values: ProposalValues
}

struct ProposalValues: Codable, Sendable, Equatable {
    let farmID: UUID?
    let cropID: UUID?
    /// Optional so snapshots written before blocks existed stay decodable.
    var blockID: UUID? = nil
    let activityType: ActivityType?
    let date: Date?
    let quantity: Double?
    let unit: String?
    let pricePerUnit: Int?
    let totalValue: Int?
    let paymentState: PaymentState?
    var costCategory: CostCategory? = nil
    var observationCategory: ObservationCategory? = nil
    var linkedActivityID: UUID? = nil
    let notes: String?
    let confidence: ExtractionConfidence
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
    /// Blocks have no meaning without their crop, so they cascade. Confirmed
    /// activities keep their `blockID` regardless, the way they keep `cropID`.
    @Relationship(deleteRule: .cascade, inverse: \Block.crop) var blocks: [Block] = []
    @Relationship(deleteRule: .cascade, inverse: \Program.crop) var programs: [Program] = []
    /// A dashboard is a lens, so deleting a crop takes its lenses and leaves every
    /// confirmed record exactly where it was.
    @Relationship(deleteRule: .cascade, inverse: \DashboardSpec.crop) var dashboardSpecs: [DashboardSpec] = []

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

/// A named zone inside a crop, with a stable ID and an area.
///
/// `Crop.blockLabel` stays readable for legacy rows, but zoning that has to carry
/// land state, costs, and program membership needs an identity that survives a
/// rename. A block's *state* — cleared, replanted, untouched — is never stored
/// here; it is folded from confirmed activities by `LandState`.
@Model
final class Block {
    @Attribute(.unique) var id: UUID
    var cropID: UUID
    var label: String
    var areaHa: Double
    /// nil until the block is (re)planted; a fold over `plant` records is the truth
    /// for partial progress, while this records the date the owner considers the start.
    var plantedAt: Date?
    var displayOrder: Int
    var isSynthetic: Bool
    var seedVersion: String?
    var createdAt: Date
    var crop: Crop?
    @Relationship(deleteRule: .nullify, inverse: \Activity.block) var activities: [Activity] = []

    init(
        id: UUID = UUID(),
        crop: Crop,
        label: String,
        areaHa: Double,
        plantedAt: Date? = nil,
        displayOrder: Int = 0,
        isSynthetic: Bool = false,
        seedVersion: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.cropID = crop.id
        self.label = label
        self.areaHa = max(0, areaHa)
        self.plantedAt = plantedAt
        self.displayOrder = displayOrder
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
        self.createdAt = createdAt
        self.crop = crop
    }
}

/// One period's target inside a program.
struct ProgramTarget: Codable, Sendable, Equatable, Identifiable {
    var periodStart: Date
    var periodEnd: Date
    /// The land-state metric this period is measured against: `clearedHa`,
    /// `replantedHa`. A metric the app cannot derive is never a target.
    var metric: String
    var target: Double
    /// Optional focus blocks. `nil` means the whole crop.
    var blockIDs: [UUID]?

    var id: String { "\(periodStart.timeIntervalSince1970)-\(metric)" }

    enum Metric: String, CaseIterable, Sendable {
        case clearedHa
        case replantedHa

        var displayName: String {
            switch self {
            case .clearedHa: "Cleared"
            case .replantedHa: "Replanted"
            }
        }
    }

    var resolvedMetric: Metric? { Metric(rawValue: metric) }
}

/// One version of a program's targets, kept so the screen can say what the plan was
/// when a decision was made.
struct ProgramTargetRevision: Codable, Sendable, Equatable {
    var date: Date
    var summary: String
    var targets: [ProgramTarget]
}

/// A multi-period intent: "Replant 50 ha over 4 years".
///
/// Progress is always **derived actuals against stored targets** — the actuals come
/// from the same `LandState` fold the block board reads, so a program can never
/// disagree with the board beside it. Editing targets appends a revision rather than
/// replacing one, the same way a proposal keeps its history.
@Model
final class Program {
    @Attribute(.unique) var id: UUID
    var cropID: UUID
    var name: String
    /// "replant" | "establishment" | a custom word the owner used.
    var kind: String
    var startDate: Date
    var endDate: Date
    private(set) var targetsData: Data
    private(set) var revisionHistoryData: Data?
    var isArchived: Bool
    var createdAt: Date
    var isSynthetic: Bool
    var seedVersion: String?
    var crop: Crop?

    init(
        id: UUID = UUID(),
        crop: Crop,
        name: String,
        kind: String,
        startDate: Date,
        endDate: Date,
        targets: [ProgramTarget],
        isArchived: Bool = false,
        createdAt: Date = Date(),
        isSynthetic: Bool = false,
        seedVersion: String? = nil
    ) {
        self.id = id
        self.cropID = crop.id
        self.name = name
        self.kind = kind
        self.startDate = startDate
        self.endDate = endDate
        self.targetsData = (try? JSONEncoder().encode(targets)) ?? Data()
        self.revisionHistoryData = try? JSONEncoder().encode([
            ProgramTargetRevision(date: createdAt, summary: "Created", targets: targets)
        ])
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
        self.crop = crop
    }

    var targets: [ProgramTarget] {
        (try? JSONDecoder().decode([ProgramTarget].self, from: targetsData)) ?? []
    }

    var revisionHistory: [ProgramTargetRevision] {
        guard let revisionHistoryData else { return [] }
        return (try? JSONDecoder().decode([ProgramTargetRevision].self, from: revisionHistoryData)) ?? []
    }

    /// Replaces the current targets and keeps the previous plan readable.
    func reviseTargets(_ targets: [ProgramTarget], summary: String, at date: Date = Date()) {
        targetsData = (try? JSONEncoder().encode(targets)) ?? targetsData
        let history = revisionHistory + [
            ProgramTargetRevision(date: date, summary: summary, targets: targets)
        ]
        revisionHistoryData = try? JSONEncoder().encode(history)
    }
}

/// One accepted change to a dashboard, kept forever.
///
/// Dashboards get the same append-only memory as proposals: nothing is lost when a
/// composition changes, and "undo" is re-applying the previous revision rather than
/// a special code path.
struct DashboardRevision: Codable, Sendable, Equatable, Identifiable {
    enum Source: String, Codable, Sendable {
        case seed
        case prompt
        case manual
    }

    var date: Date
    var source: Source
    var summary: String
    var goal: String
    var modulesSnapshot: [ModuleInstance]

    var id: String { "\(date.timeIntervalSince1970)-\(source.rawValue)" }
}

/// The confirmed composition of one crop's dashboard.
///
/// A spec is a **lens over the ledger**, never a silo: every module in it binds to a
/// named query over confirmed records. Deleting or re-prompting a dashboard changes
/// what the owner sees and touches no data at all.
@Model
final class DashboardSpec {
    @Attribute(.unique) var id: UUID
    var cropID: UUID
    /// The owner's own words for what this screen is for.
    var goal: String
    private(set) var modulesData: Data
    private(set) var revisionHistoryData: Data?
    /// Questions the prompt could not answer, kept so they can be asked on the
    /// dashboard instead of guessed at during setup.
    private(set) var dataGapsData: Data?
    var isArchived: Bool
    var createdAt: Date
    var updatedAt: Date
    var isSynthetic: Bool
    var seedVersion: String?
    var crop: Crop?

    init(
        id: UUID = UUID(),
        crop: Crop,
        goal: String,
        modules: [ModuleInstance],
        source: DashboardRevision.Source = .seed,
        summary: String = "Created",
        createdAt: Date = Date(),
        isSynthetic: Bool = false,
        seedVersion: String? = nil
    ) {
        self.id = id
        self.cropID = crop.id
        self.goal = goal
        self.modulesData = (try? JSONEncoder().encode(modules)) ?? Data()
        self.revisionHistoryData = try? JSONEncoder().encode([
            DashboardRevision(
                date: createdAt,
                source: source,
                summary: summary,
                goal: goal,
                modulesSnapshot: modules
            )
        ])
        self.isArchived = false
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.isSynthetic = isSynthetic
        self.seedVersion = seedVersion
        self.crop = crop
    }

    var modules: [ModuleInstance] {
        (try? JSONDecoder().decode([ModuleInstance].self, from: modulesData)) ?? []
    }

    var revisionHistory: [DashboardRevision] {
        guard let revisionHistoryData else { return [] }
        return (try? JSONDecoder().decode([DashboardRevision].self, from: revisionHistoryData)) ?? []
    }

    var dataGaps: [DataGap] {
        guard let dataGapsData else { return [] }
        return (try? JSONDecoder().decode([DataGap].self, from: dataGapsData)) ?? []
    }

    func applyDataGaps(_ gaps: [DataGap]) {
        dataGapsData = gaps.isEmpty ? nil : try? JSONEncoder().encode(gaps)
    }

    /// Applies a validated composition and appends the revision that produced it.
    ///
    /// Validation happens before this is ever called: a spec on disk is a spec the
    /// owner confirmed, so the store never holds a composition that fails its own rules.
    func apply(
        modules: [ModuleInstance],
        goal: String? = nil,
        source: DashboardRevision.Source,
        summary: String,
        at date: Date = Date()
    ) {
        if let goal { self.goal = goal }
        modulesData = (try? JSONEncoder().encode(modules)) ?? modulesData
        updatedAt = date
        let history = revisionHistory + [
            DashboardRevision(
                date: date,
                source: source,
                summary: summary,
                goal: self.goal,
                modulesSnapshot: modules
            )
        ]
        revisionHistoryData = try? JSONEncoder().encode(history)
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
    /// Additive. Unmatched block wording stays in notes rather than guessing a zone.
    var proposedBlockID: UUID? = nil
    var proposedActivityType: ActivityType?
    var proposedDate: Date?
    var proposedQuantity: Double?
    var proposedUnit: String?
    var proposedPricePerUnit: Int?
    var proposedTotalValue: Int?
    var proposedPaymentState: PaymentState? = nil
    /// Categories persist as raw strings so a value written by a later build reads
    /// back as "uncategorised" instead of making the whole draft undecodable.
    var proposedCostCategoryRaw: String? = nil
    var proposedObservationCategoryRaw: String? = nil
    /// The observation this record answers — the treatment purchase pointing at the
    /// worms that caused it. One event, three views: cost, watchlist, seasonality.
    var proposedLinkedActivityID: UUID? = nil
    var proposedNotes: String?
    var confidence: ExtractionConfidence
    var modelUsed: String?
    var wasEditedByUser: Bool
    var failureMessage: String?
    /// Additive persistence fields. `proposalHistoryData` is append-only so a
    /// retry or owner edit cannot replace what the extractor originally said.
    private(set) var proposalHistoryData: Data? = nil
    private(set) var failureHistoryData: Data? = nil
    var duplicateOfEvidenceID: UUID? = nil
    var filedAt: Date? = nil
    var retryCount: Int = 0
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
        proposedBlockID: UUID? = nil,
        proposedActivityType: ActivityType? = nil,
        proposedDate: Date? = nil,
        proposedQuantity: Double? = nil,
        proposedUnit: String? = nil,
        proposedPricePerUnit: Int? = nil,
        proposedTotalValue: Int? = nil,
        proposedPaymentState: PaymentState? = nil,
        proposedCostCategory: CostCategory? = nil,
        proposedObservationCategory: ObservationCategory? = nil,
        proposedLinkedActivityID: UUID? = nil,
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
        self.proposedBlockID = proposedBlockID
        self.proposedActivityType = proposedActivityType
        self.proposedDate = proposedDate
        self.proposedQuantity = proposedQuantity
        self.proposedUnit = proposedUnit
        self.proposedPricePerUnit = proposedPricePerUnit
        self.proposedTotalValue = proposedTotalValue
        self.proposedPaymentState = proposedPaymentState
        self.proposedCostCategoryRaw = proposedCostCategory?.rawValue
        self.proposedObservationCategoryRaw = proposedObservationCategory?.rawValue
        self.proposedLinkedActivityID = proposedLinkedActivityID
        self.proposedNotes = proposedNotes
        self.confidence = confidence
        self.modelUsed = modelUsed
        self.wasEditedByUser = wasEditedByUser
        self.failureMessage = failureMessage
        self.proposalHistoryData = nil
        self.failureHistoryData = failureMessage.flatMap { Self.encode([$0]) }
        self.duplicateOfEvidenceID = nil
        self.filedAt = nil
        self.retryCount = 0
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
            status: .failed,
            confidence: .manual,
            failureMessage: failureMessage,
            createdAt: createdAt,
            isSynthetic: isSynthetic,
            seedVersion: seedVersion
        )
    }

    var proposedCostCategory: CostCategory? {
        get { proposedCostCategoryRaw.flatMap(CostCategory.init(rawValue:)) }
        set { proposedCostCategoryRaw = newValue?.rawValue }
    }

    var proposedObservationCategory: ObservationCategory? {
        get { proposedObservationCategoryRaw.flatMap(ObservationCategory.init(rawValue:)) }
        set { proposedObservationCategoryRaw = newValue?.rawValue }
    }

    var proposalHistory: [ProposalProvenanceSnapshot] {
        Self.decode(proposalHistoryData, as: [ProposalProvenanceSnapshot].self) ?? []
    }

    var failureHistory: [String] {
        Self.decode(failureHistoryData, as: [String].self) ?? []
    }

    /// Makes an explicit owner decision to keep evidence without creating a
    /// farm record. Repeating the action is safe and returns the same draft.
    @MainActor
    static func fileOnly(
        draft: ExtractionDraft,
        in context: ModelContext,
        filedAt: Date = Date(),
        saveChanges: Bool = true
    ) throws {
        if draft.status == .filed { return }
        guard draft.status == .pending || draft.status == .failed || draft.status == .duplicate else {
            throw DraftLifecycleError.draftNotFileable
        }
        guard draft.evidence != nil else { throw DraftLifecycleError.sourceEvidenceMissing }
        draft.status = .filed
        draft.filedAt = filedAt
        draft.confirmedAt = filedAt
        if saveChanges {
            do { try context.save() } catch { context.rollback(); throw error }
        }
    }

    func beginManualReview() {
        guard status == .failed || status == .duplicate else { return }
        status = .pending
    }

    func recordProposal(_ proposal: ExtractionProposal, outcome: ExtractionOutcome, createdAt: Date = Date()) {
        proposedFarmID = proposal.farmID
        proposedCropID = proposal.cropID
        proposedBlockID = proposal.blockID
        proposedActivityType = proposal.activityType
        proposedDate = proposal.date
        proposedQuantity = proposal.quantity
        proposedUnit = proposal.unit
        proposedPricePerUnit = proposal.pricePerUnit
        proposedTotalValue = proposal.totalValue
        proposedPaymentState = proposal.paymentState
        proposedCostCategory = proposal.costCategory
        proposedObservationCategory = proposal.observationCategory
        proposedLinkedActivityID = proposal.linkedActivityID
        proposedNotes = proposal.notes
        confidence = proposal.confidence
        modelUsed = outcome.model
        failureMessage = nil
        status = .pending
        retryCount += 1
        let snapshot = ProposalProvenanceSnapshot(
            version: proposalHistory.count + 1,
            extractionMode: outcome.mode.persistenceValue,
            model: outcome.model,
            createdAt: createdAt,
            observedFields: proposal.observedFields.sorted(),
            inferredFields: proposal.inferredFields.sorted(),
            values: ProposalValues(
                farmID: proposal.farmID, cropID: proposal.cropID, blockID: proposal.blockID,
                activityType: proposal.activityType, date: proposal.date,
                quantity: proposal.quantity, unit: proposal.unit,
                pricePerUnit: proposal.pricePerUnit, totalValue: proposal.totalValue,
                paymentState: proposal.paymentState,
                costCategory: proposal.costCategory,
                observationCategory: proposal.observationCategory,
                linkedActivityID: proposal.linkedActivityID,
                notes: proposal.notes,
                confidence: proposal.confidence
            )
        )
        proposalHistoryData = Self.encode(proposalHistory + [snapshot])
    }

    func recordFailure(_ message: String) {
        failureMessage = message
        status = .failed
        failureHistoryData = Self.encode(failureHistory + [message])
    }

    private static func encode<T: Encodable>(_ value: T) -> Data? {
        try? JSONEncoder().encode(value)
    }

    private static func decode<T: Decodable>(_ data: Data?, as type: T.Type) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

enum DraftLifecycleError: LocalizedError, Equatable {
    case draftNotFileable
    case sourceEvidenceMissing

    var errorDescription: String? {
        switch self {
        case .draftNotFileable: "Only a pending, failed, or duplicate draft can be filed."
        case .sourceEvidenceMissing: "The draft has no source evidence to file."
        }
    }
}

@Model
final class Activity {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var farmID: UUID
    private(set) var cropID: UUID?
    /// Additive. A confirmed record keeps its block ID even if the block is later
    /// removed, exactly as it keeps `cropID`.
    private(set) var blockID: UUID? = nil
    private(set) var activityType: ActivityType
    private(set) var date: Date
    private(set) var quantity: Double?
    private(set) var unit: String?
    private(set) var pricePerUnit: Int?
    private(set) var totalValue: Int?
    private(set) var paymentState: PaymentState? = nil
    private(set) var costCategoryRaw: String? = nil
    private(set) var observationCategoryRaw: String? = nil
    /// The confirmed observation this record follows up on, when one was proposed
    /// and accepted. Never inferred at read time — a link is a stated fact.
    private(set) var linkedActivityID: UUID? = nil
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
    private(set) var block: Block?
    private(set) var evidence: SourceEvidence?
    private(set) var draft: ExtractionDraft?

    private init(
        id: UUID = UUID(),
        confirming draft: ExtractionDraft,
        farm: Farm,
        crop: Crop?,
        block: Block?,
        evidence: SourceEvidence,
        confirmedAt: Date
    ) {
        self.id = id
        self.farmID = draft.proposedFarmID!
        self.cropID = draft.proposedCropID
        self.blockID = block?.id
        self.activityType = draft.proposedActivityType!
        self.date = draft.proposedDate!
        self.quantity = draft.proposedQuantity
        self.unit = draft.proposedUnit
        self.pricePerUnit = draft.proposedPricePerUnit
        self.totalValue = draft.proposedTotalValue
        self.paymentState = draft.proposedActivityType == .sell
            ? draft.proposedPaymentState
            : nil
        // A category only belongs on a record whose kind can carry it: a sale has no
        // cost category, and a fertilizer purchase is not an observation.
        self.costCategoryRaw = draft.proposedActivityType.map(Activity.carriesCost(_:)) == true
            ? draft.proposedCostCategoryRaw
            : nil
        self.observationCategoryRaw = draft.proposedActivityType == .observation
            ? draft.proposedObservationCategoryRaw
            : nil
        self.linkedActivityID = draft.proposedLinkedActivityID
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
        self.block = block
        self.evidence = evidence
        self.draft = draft
    }

    var costCategory: CostCategory? {
        costCategoryRaw.flatMap(CostCategory.init(rawValue:))
    }

    var observationCategory: ObservationCategory? {
        observationCategoryRaw.flatMap(ObservationCategory.init(rawValue:))
    }

    /// Whether a record of this kind can carry money out, and therefore a cost
    /// category. Mirrors `FarmAnalytics.costValue`, which is the only place that
    /// decides what counts as spend.
    static func carriesCost(_ type: ActivityType) -> Bool {
        switch type {
        case .buyInput, .fertilize, .spray, .trim, .clearLand, .plant: true
        case .sell, .harvest, .transferMoney, .observation: false
        }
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
            guard fetchedCrop.farmID == farm.id else {
                throw ConfirmationError.destinationMismatch("crop")
            }
            crop = fetchedCrop
        }

        // A block is a zone *inside* a crop, so it inherits the same routing
        // invariant the crop has against its farm: never silently reassign.
        var block: Block?
        if let proposedBlockID = draft.proposedBlockID {
            let blockDescriptor = FetchDescriptor<Block>(
                predicate: #Predicate<Block> { block in
                    block.id == proposedBlockID
                }
            )
            guard let fetchedBlock = try context.fetch(blockDescriptor).first else {
                throw ConfirmationError.destinationMissing("block")
            }
            guard let crop, fetchedBlock.cropID == crop.id else {
                throw ConfirmationError.destinationMismatch("block")
            }
            block = fetchedBlock
        }

        // A follow-up link is only meaningful if it points at a confirmed
        // observation on the same crop. Anything else would be a number on the pest
        // watch with nothing behind it.
        if let linkedID = draft.proposedLinkedActivityID {
            let linkedDescriptor = FetchDescriptor<Activity>(
                predicate: #Predicate<Activity> { activity in
                    activity.id == linkedID
                }
            )
            guard let linked = try context.fetch(linkedDescriptor).first else {
                throw ConfirmationError.destinationMissing("linked record")
            }
            guard linked.activityType == .observation else {
                throw ConfirmationError.destinationMismatch("linked record")
            }
            guard linked.cropID == draft.proposedCropID else {
                throw ConfirmationError.destinationMismatch("linked record")
            }
        }

        let activity = Activity(
            id: activityID,
            confirming: draft,
            farm: farm,
            crop: crop,
            block: block,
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
    case destinationMismatch(String)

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
        case .destinationMismatch(let kind):
            switch kind {
            case "block": "The selected block does not belong to the selected crop."
            case "linked record": "A follow-up must point at a confirmed observation on the same crop."
            default: "The selected \(kind) does not belong to the selected farm."
            }
        }
    }
}

enum SekebunSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Farm.self, Crop.self, SourceEvidence.self, ExtractionDraft.self, Activity.self]
    }
}

/// Adds `Block`, `Program`, and their additive references. Every new field is
/// optional or defaulted, so a V1 store opens under V2 as a lightweight migration:
/// legacy rows read back with no blocks, no programs, and `blockID == nil`.
enum SekebunSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            Farm.self, Crop.self, Block.self, Program.self, DashboardSpec.self,
            SourceEvidence.self, ExtractionDraft.self, Activity.self
        ]
    }
}

/// The schema the app opens. Kept as one name so a future version bump touches
/// this line rather than every call site.
enum SekebunSchema {
    static var current: [any PersistentModel.Type] { SekebunSchemaV2.models }
}
