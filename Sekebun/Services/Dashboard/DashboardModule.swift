import Foundation

/// A dashboard is a **composition of hand-designed modules**, never generated UI.
///
/// `ModuleID` is a closed enum for exactly that reason: the compiler in §4 selects,
/// configures, and orders entries from this list, and an ID outside it cannot be
/// rendered, validated, or persisted into a spec. Adding a module is a deliberate
/// design act in this file, not something a prompt can do at runtime.
enum ModuleID: String, Codable, CaseIterable, Sendable {
    case verdict
    case attention
    case moneyInstrument
    case seasonBand
    case harvestRounds
    case ledgerTail
    case blockBoard
    case programProgress
    case cashflowBridge
    case costBreakdown
    case pestWatch
    case observationSeasonality
    case milestone

    // MARK: Transitional
    //
    // The durian establishment screen predates the catalog. These three keep the
    // screen byte-identical while the registry lands; CP-C replaces them with
    // `milestone`, `costBreakdown`, `pestWatch`, and `observationSeasonality`.
    // They are not proposable, so no prompt can compile a dashboard onto them.
    case durianJourney
    case durianCosts
    case durianInvestment
}

/// The layout grammar's vocabulary. A module declares what *kind* of thing it is;
/// the renderer and the validator both read the declaration rather than special-casing
/// module identities.
enum ModuleSizeClass: String, Codable, CaseIterable, Sendable {
    /// The one sentence and hero figure the screen is about.
    case lead
    /// A chart you read by touching it.
    case instrument
    /// A grid of cells on one sunken surface — tiles, never cards-in-cards.
    case board
    /// A single horizontal run: a countdown, a progress bar, a season.
    case strip
    /// Dense, hairline-ruled lines. Solid surface, no glass.
    case rows
    /// Full-width context that is not itself a reading.
    case band
}

/// Where a module sits in the fixed slot order.
///
/// Size class alone cannot order a screen: attention and the ledger tail are both
/// `rows`, but one opens the screen and the other always closes it. The slot is the
/// ordering fact; the size class is the styling fact.
enum DashboardSlot: Int, Codable, CaseIterable, Sendable, Comparable {
    case lead = 0
    case attention = 1
    case band = 2
    case instrument = 3
    case board = 4
    case strip = 5
    case rows = 6
    case ledgerTail = 7

    static func < (lhs: DashboardSlot, rhs: DashboardSlot) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// How many modules this slot may hold. The budget is what keeps a compiled
    /// screen from becoming a card pile: if two modules compete at a squint, the
    /// budget was wrong, not the instance.
    var budget: Int {
        switch self {
        case .lead, .attention, .band, .strip, .ledgerTail: 1
        case .instrument, .board, .rows: 2
        }
    }
}

/// What a module needs from the ledger before it can say anything true.
///
/// A module that renders on nothing is not empty, it is *waiting*, and the
/// difference is what the instructive empty state and the `dataGaps` questions are
/// built from.
enum ModuleDataRequirement: String, Codable, CaseIterable, Sendable {
    case confirmedActivities
    case blocks
    case harvestRecords
    case costRecords
    case estimatedHarvestDate
}

/// One catalog entry: everything about a module that is not its drawing code.
///
/// The renderer lives in the view layer and switches exhaustively over `ModuleID`,
/// so a module cannot be registered here without also being drawn — the compiler
/// enforces the pairing that a closure stored in this struct would not.
struct DashboardModuleEntry: Identifiable, Sendable {
    let id: ModuleID
    /// The owner-facing name, used by the tune sheet and the proposal receipt.
    let name: String
    let sizeClass: ModuleSizeClass
    let slot: DashboardSlot
    let configSchema: [ModuleConfigField]
    let dataRequirements: [ModuleDataRequirement]
    /// What the module says when it has nothing yet — an instruction, never
    /// "no data". Rendered verbatim.
    let emptyState: String
    /// Plain-sentence hints the compiler uses to choose this module, and the tune
    /// sheet shows as the module's "why".
    let whenUseful: String
    /// Crop types the module is meaningful for. Empty means every crop.
    let cropHints: [CropType]
    /// Stages the module is most useful in. Empty means every stage.
    let stageHints: [CropStage]
    /// Transitional entries render but may not be selected by a compiled proposal.
    let isProposable: Bool
}

/// One validated configuration key. The compiler may only produce values that fit.
struct ModuleConfigField: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        case boolean
        case integer(range: ClosedRange<Int>)
        case enumeration(cases: [String])
        /// A UUID that must resolve to a real block on the module's crop.
        case blockReference
    }

    let key: String
    let kind: Kind
    let isRequired: Bool

    init(_ key: String, _ kind: Kind, isRequired: Bool = false) {
        self.key = key
        self.kind = kind
        self.isRequired = isRequired
    }
}

/// One placed module: which catalog entry, configured how.
///
/// `moduleID` is stored as a plain string rather than the enum so a spec written by
/// a newer build stays *decodable* by an older one and fails validation loudly,
/// instead of failing to decode and silently taking the whole dashboard with it.
struct ModuleInstance: Codable, Equatable, Sendable, Identifiable {
    var moduleID: String
    var config: [String: JSONValue]

    init(_ module: ModuleID, config: [String: JSONValue] = [:]) {
        self.moduleID = module.rawValue
        self.config = config
    }

    init(moduleID: String, config: [String: JSONValue] = [:]) {
        self.moduleID = moduleID
        self.config = config
    }

    var id: String { moduleID }
    var module: ModuleID? { ModuleID(rawValue: moduleID) }
    var entry: DashboardModuleEntry? { module.flatMap(ModuleCatalog.entry(for:)) }
}

/// A minimal JSON value, so module config can be persisted and diffed without
/// inventing a per-module Codable type for every entry in the catalog.
enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported module configuration value."
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String? { if case .string(let value) = self { return value }; return nil }
    var intValue: Int? { if case .int(let value) = self { return value }; return nil }
    var boolValue: Bool? { if case .bool(let value) = self { return value }; return nil }
}
