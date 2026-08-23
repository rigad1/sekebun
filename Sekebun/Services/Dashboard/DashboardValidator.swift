import Foundation

/// Why a composition was rejected.
///
/// These are shown to a re-prompt (the compiler retries once with the errors) and
/// used to keep the manual tune sheet honest. They are never shown raw to the owner.
enum DashboardValidationError: Equatable, Sendable, CustomStringConvertible {
    case unknownModule(String)
    case notProposable(String)
    case duplicateModule(String)
    case slotOverBudget(slot: DashboardSlot, count: Int, budget: Int)
    case tooManyLeads(Int)
    case ledgerTailMissing
    case unknownConfigKey(module: String, key: String)
    case invalidConfigValue(module: String, key: String, reason: String)
    case missingRequiredConfig(module: String, key: String)
    case unresolvedBlockReference(module: String, key: String)
    case empty

    var description: String {
        switch self {
        case .unknownModule(let id):
            "\"\(id)\" is not a module in the catalog."
        case .notProposable(let id):
            "\"\(id)\" cannot be selected by a proposal."
        case .duplicateModule(let id):
            "\"\(id)\" appears more than once."
        case .slotOverBudget(let slot, let count, let budget):
            "The \(slot) slot holds \(count) modules; the limit is \(budget)."
        case .tooManyLeads(let count):
            "A screen has one hero figure; this composition has \(count)."
        case .ledgerTailMissing:
            "Every dashboard ends in its records."
        case .unknownConfigKey(let module, let key):
            "\"\(module)\" has no setting called \"\(key)\"."
        case .invalidConfigValue(let module, let key, let reason):
            "\"\(module).\(key)\" is invalid: \(reason)."
        case .missingRequiredConfig(let module, let key):
            "\"\(module)\" needs \"\(key)\"."
        case .unresolvedBlockReference(let module, let key):
            "\"\(module).\(key)\" points at a block that does not exist on this crop."
        case .empty:
            "A dashboard needs at least one module."
        }
    }
}

/// What the composition is being validated against: the crop's real blocks, so a
/// config referencing a zone that does not exist fails here rather than rendering
/// an empty module the owner cannot explain.
struct DashboardValidationContext: Sendable {
    var blockIDs: Set<UUID>
    /// Manual editing may place a transitional module that a prompt may not.
    var allowsNonProposableModules: Bool

    init(blockIDs: Set<UUID> = [], allowsNonProposableModules: Bool = false) {
        self.blockIDs = blockIDs
        self.allowsNonProposableModules = allowsNonProposableModules
    }
}

/// The deterministic gate, run **before the owner ever sees a proposal**.
///
/// This is what makes it safe for a prompt to compose a screen: the model may only
/// pick from the catalog, only configure what the catalog declares, and only within
/// the layout budget. A proposal that fails is retried once with these errors and
/// then falls back to a template — it never reaches the review screen half-valid.
enum DashboardValidator {

    static func validate(
        _ modules: [ModuleInstance],
        context: DashboardValidationContext = DashboardValidationContext()
    ) -> [DashboardValidationError] {
        var errors: [DashboardValidationError] = []

        guard !modules.isEmpty else { return [.empty] }

        var seen = Set<String>()
        var slotCounts: [DashboardSlot: Int] = [:]
        var leadCount = 0

        for instance in modules {
            guard let entry = instance.entry else {
                errors.append(.unknownModule(instance.moduleID))
                continue
            }
            if !entry.isProposable && !context.allowsNonProposableModules {
                errors.append(.notProposable(instance.moduleID))
            }
            if !seen.insert(instance.moduleID).inserted {
                errors.append(.duplicateModule(instance.moduleID))
            }
            slotCounts[entry.slot, default: 0] += 1
            if entry.sizeClass == .lead { leadCount += 1 }
            errors.append(contentsOf: validateConfig(instance, entry: entry, context: context))
        }

        for (slot, count) in slotCounts.sorted(by: { $0.key < $1.key }) where count > slot.budget {
            errors.append(.slotOverBudget(slot: slot, count: count, budget: slot.budget))
        }
        if leadCount > 1 {
            errors.append(.tooManyLeads(leadCount))
        }
        if !modules.contains(where: { $0.module == .ledgerTail }) {
            errors.append(.ledgerTailMissing)
        }

        return errors
    }

    static func isValid(
        _ modules: [ModuleInstance],
        context: DashboardValidationContext = DashboardValidationContext()
    ) -> Bool {
        validate(modules, context: context).isEmpty
    }

    /// Repairs what can be repaired without guessing at intent: drop unknown and
    /// duplicate modules, trim slots back to budget keeping the earliest, and make
    /// sure the records still close the screen.
    ///
    /// Used for a spec read back from disk, never to launder a failed proposal —
    /// a proposal the owner has not seen must fail loudly and fall back.
    static func repaired(_ modules: [ModuleInstance]) -> [ModuleInstance] {
        var seen = Set<String>()
        var slotCounts: [DashboardSlot: Int] = [:]
        var kept: [ModuleInstance] = []

        for instance in ModuleCatalog.ordered(modules) {
            guard let entry = instance.entry, seen.insert(instance.moduleID).inserted else { continue }
            let count = slotCounts[entry.slot, default: 0]
            guard count < entry.slot.budget else { continue }
            slotCounts[entry.slot] = count + 1
            kept.append(instance)
        }

        if !kept.contains(where: { $0.module == .ledgerTail }) {
            kept.append(ModuleInstance(.ledgerTail))
        }
        return kept
    }

    // MARK: - Config

    private static func validateConfig(
        _ instance: ModuleInstance,
        entry: DashboardModuleEntry,
        context: DashboardValidationContext
    ) -> [DashboardValidationError] {
        var errors: [DashboardValidationError] = []
        let schema = Dictionary(uniqueKeysWithValues: entry.configSchema.map { ($0.key, $0) })

        for key in instance.config.keys where schema[key] == nil {
            errors.append(.unknownConfigKey(module: instance.moduleID, key: key))
        }

        for field in entry.configSchema {
            guard let value = instance.config[field.key] else {
                if field.isRequired {
                    errors.append(.missingRequiredConfig(module: instance.moduleID, key: field.key))
                }
                continue
            }
            switch field.kind {
            case .boolean:
                if value.boolValue == nil {
                    errors.append(
                        .invalidConfigValue(module: instance.moduleID, key: field.key, reason: "expected true or false")
                    )
                }
            case .integer(let range):
                guard let number = value.intValue else {
                    errors.append(
                        .invalidConfigValue(module: instance.moduleID, key: field.key, reason: "expected a whole number")
                    )
                    continue
                }
                if !range.contains(number) {
                    errors.append(
                        .invalidConfigValue(
                            module: instance.moduleID,
                            key: field.key,
                            reason: "must be between \(range.lowerBound) and \(range.upperBound)"
                        )
                    )
                }
            case .enumeration(let cases):
                guard let string = value.stringValue else {
                    errors.append(
                        .invalidConfigValue(module: instance.moduleID, key: field.key, reason: "expected one of \(cases.joined(separator: ", "))")
                    )
                    continue
                }
                if !cases.contains(string) {
                    errors.append(
                        .invalidConfigValue(
                            module: instance.moduleID,
                            key: field.key,
                            reason: "\"\(string)\" is not one of \(cases.joined(separator: ", "))"
                        )
                    )
                }
            case .blockReference:
                guard let string = value.stringValue, let id = UUID(uuidString: string) else {
                    errors.append(
                        .invalidConfigValue(module: instance.moduleID, key: field.key, reason: "expected a block identifier")
                    )
                    continue
                }
                if !context.blockIDs.contains(id) {
                    errors.append(.unresolvedBlockReference(module: instance.moduleID, key: field.key))
                }
            }
        }

        return errors
    }
}
