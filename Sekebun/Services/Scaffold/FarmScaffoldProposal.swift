import Foundation

/// Where a proposed value came from. The same legend Review already uses, so the
/// scaffold receipt reads like every other proposal in the app.
enum ScaffoldFieldOrigin: String, Codable, Sendable {
    case observed
    case inferred
}

/// One proposed crop inside a scaffold.
struct ScaffoldCrop: Codable, Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    var type: CropType
    var name: String
    var areaHa: Double?
    var treeCount: Int?
    var stage: CropStage
    var estimatedHarvestDate: Date?
}

/// One proposed block.
struct ScaffoldBlock: Codable, Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    /// The `ScaffoldCrop.id` this block belongs to.
    var cropRef: UUID
    var label: String
    var areaHa: Double
}

/// A program the prompt described, with its per-period targets.
struct ScaffoldProgram: Codable, Equatable, Sendable {
    var name: String
    var kind: String
    var startDate: Date
    var endDate: Date
    var targets: [ProgramTarget]
}

/// A baseline the owner actually stated in the prompt.
///
/// It becomes a normal confirmed `Activity` whose source evidence is the prompt
/// itself, so tapping the number reaches the records and then the owner's own words.
/// Nothing here is created unless the prompt said it.
struct ScaffoldBaseline: Codable, Equatable, Sendable, Identifiable {
    var id: UUID = UUID()
    var blockRef: UUID
    /// `clearedHa` or `replantedHa`.
    var metric: String
    var value: Double
    /// The exact words in the prompt this came from.
    var quotedSpan: String
}

/// A question the prompt could not answer.
///
/// What the prompt can't know becomes a question, not a guess. Each gap carries the
/// capture it would prefill, so answering it travels the normal
/// capture → review → confirm path and produces an ordinary confirmed record.
struct DataGap: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var question: String
    /// The wording capture opens with, which the owner edits before confirming.
    var suggestedText: String
    /// The kind of record that would answer this. `nil` when any record would.
    var activityType: ActivityType?
    /// Set when the question is about one zone.
    var blockLabel: String?
    var askedAt: Date

    init(
        id: String,
        question: String,
        suggestedText: String,
        activityType: ActivityType? = nil,
        blockLabel: String? = nil,
        askedAt: Date
    ) {
        self.id = id
        self.question = question
        self.suggestedText = suggestedText
        self.activityType = activityType
        self.blockLabel = blockLabel
        self.askedAt = askedAt
    }
}

/// A composition the compiler proposes, before validation and before the owner sees it.
struct DashboardProposal: Codable, Equatable, Sendable {
    var goal: String
    var modules: [ModuleInstance]
    /// Present on a re-prompt: what this proposal changes about the current screen.
    var changes: [String] = []
    /// One plain sentence per module, so an addition can always say why.
    var rationale: [String: String] = [:]
    var dataGaps: [DataGap] = []
}

/// Everything a prompt compiles into, as a proposal. Nothing here is state until the
/// owner confirms it on the review screen.
struct FarmScaffoldProposal: Equatable, Sendable {
    var prompt: String
    var farmName: String
    var location: String?
    var crops: [ScaffoldCrop]
    var blocks: [ScaffoldBlock]
    var program: ScaffoldProgram?
    var baselines: [ScaffoldBaseline]
    var dashboard: DashboardProposal
    var dataGaps: [DataGap]
    var fieldOrigins: [String: ScaffoldFieldOrigin]
    /// `live` or `deterministic-template`, recorded on everything this creates.
    var mode: String

    func blocks(for crop: ScaffoldCrop) -> [ScaffoldBlock] {
        blocks.filter { $0.cropRef == crop.id }
    }

    func origin(_ field: String) -> ScaffoldFieldOrigin {
        fieldOrigins[field] ?? .inferred
    }

    var totalAreaHa: Double {
        blocks.isEmpty
            ? crops.compactMap(\.areaHa).reduce(0, +)
            : blocks.reduce(0) { $0 + $1.areaHa }
    }
}
