import Foundation

/// Compiles "add rainfall to observations" or "I mostly care about costs now" into a
/// **diff**, not a rebuild.
///
/// Re-prompting keeps what still belongs and says plainly what it is adding and
/// removing, each addition with one sentence of why. The owner confirms the diff; the
/// spec appends a revision; nothing is lost, and undo is re-applying the version
/// before it.
@MainActor
enum DashboardTuneCompiler {

    /// What the compiler proposes, alongside the composition it started from.
    struct Diff: Equatable, Sendable {
        var goal: String
        var kept: [ModuleInstance]
        var added: [ModuleInstance]
        var removed: [ModuleInstance]
        var rationale: [String: String]
        /// Errors that made the first attempt unusable. Present when the compiler
        /// fell back to a template rather than the composition it first assembled.
        var fellBack: Bool

        var modules: [ModuleInstance] {
            ModuleCatalog.ordered(kept + added)
        }

        var changes: [String] {
            added.compactMap { $0.entry.map { "Added: \($0.name)" } }
                + removed.compactMap { $0.entry.map { "Removed: \($0.name)" } }
        }

        var isEmpty: Bool { added.isEmpty && removed.isEmpty }
    }

    /// Keyword intents. Each maps a way owners actually ask for something onto the
    /// module that answers it — the compiler's prior, and the offline path.
    private struct Intent {
        let module: ModuleID
        let phrases: [String]
    }

    private static let addIntents: [Intent] = [
        Intent(module: .observationSeasonality, phrases: [
            "rainfall", "rain", "seasonality", "season pattern", "by month", "musim", "hujan"
        ]),
        Intent(module: .pestWatch, phrases: [
            "pest", "disease", "worm", "hama", "penyakit", "watchlist", "treatment"
        ]),
        Intent(module: .costBreakdown, phrases: [
            "cost", "costs", "spend", "spending", "biaya", "expense", "where the money"
        ]),
        Intent(module: .blockBoard, phrases: [
            "block", "blocks", "blok", "zone", "zones", "per block", "land"
        ]),
        Intent(module: .programProgress, phrases: [
            "program", "plan", "pace", "replant progress", "target"
        ]),
        Intent(module: .cashflowBridge, phrases: [
            "fund", "funds", "funding", "pays for", "bridge", "cashflow"
        ]),
        Intent(module: .harvestRounds, phrases: [
            "harvest round", "rounds", "cadence", "rotation", "panen", "putaran"
        ]),
        Intent(module: .moneyInstrument, phrases: [
            "revenue", "is it paying", "paying", "income", "profit", "pendapatan"
        ]),
        Intent(module: .milestone, phrases: [
            "first harvest", "countdown", "milestone", "when will it produce"
        ]),
        Intent(module: .seasonBand, phrases: [
            "season band", "where in the year", "calendar"
        ]),
        Intent(module: .attention, phrases: [
            "what needs", "next action", "decisions", "attention"
        ])
    ]

    /// "I mostly care about X now" — an exclusive ask that also drops what it does
    /// not mention. Explicit, because quietly stripping a screen is worse than
    /// adding to it.
    private static let exclusivePhrases = [
        "only care", "mostly care", "just want", "only want", "instead of", "hanya"
    ]

    private static let removePhrases = [
        "remove", "drop", "hide", "take off", "get rid of", "don't need", "do not need", "hapus"
    ]

    static func compile(
        prompt: String,
        crop: Crop,
        current: [ModuleInstance],
        currentGoal: String
    ) -> Diff {
        let lower = prompt.lowercased()
        let currentIDs = Set(current.map(\.moduleID))

        var wanted = Set<ModuleID>()
        for intent in addIntents where intent.phrases.contains(where: lower.contains) {
            wanted.insert(intent.module)
        }

        let isExclusive = exclusivePhrases.contains { lower.contains($0) }
        let isRemoval = removePhrases.contains { lower.contains($0) }

        var keptIDs: Set<String>
        var removed: [ModuleInstance] = []

        if isRemoval {
            // A removal names what to drop; everything else stays.
            let toRemove = wanted
            removed = current.filter { instance in
                guard let module = instance.module else { return false }
                return toRemove.contains(module) && !isStructural(module)
            }
            keptIDs = currentIDs.subtracting(removed.map(\.moduleID))
            wanted = []
        } else if isExclusive, !wanted.isEmpty {
            removed = current.filter { instance in
                guard let module = instance.module else { return true }
                return !wanted.contains(module) && !isStructural(module)
            }
            keptIDs = currentIDs.subtracting(removed.map(\.moduleID))
        } else {
            keptIDs = currentIDs
        }

        var kept = current.filter { keptIDs.contains($0.moduleID) }
        var added = wanted
            .subtracting(keptIDs.compactMap(ModuleID.init(rawValue:)))
            .sorted { $0.rawValue < $1.rawValue }
            .filter { ModuleCatalog.entry(for: $0)?.isProposable == true }
            .map { ModuleInstance($0) }

        // The validator, not the prompt, has the last word: an over-budget or
        // otherwise invalid composition is retried once by trimming what the prompt
        // did not ask for, and then falls back to the crop's template.
        let context = DashboardSpecStore.validationContext(for: crop, allowsNonProposableModules: false)
        var candidate = ModuleCatalog.ordered(kept + added)
        var fellBack = false

        if !DashboardValidator.isValid(candidate, context: context) {
            let trimmed = trimToBudget(kept: kept, added: added)
            kept = trimmed.kept
            added = trimmed.added
            removed = current.filter { instance in
                !(kept + added).contains { $0.moduleID == instance.moduleID }
            }
            candidate = ModuleCatalog.ordered(kept + added)
        }

        if !DashboardValidator.isValid(candidate, context: context) {
            let template = DefaultDashboards.modules(for: crop)
            kept = template.filter { currentIDs.contains($0.moduleID) }
            added = template.filter { !currentIDs.contains($0.moduleID) }
            removed = current.filter { instance in
                !template.contains { $0.moduleID == instance.moduleID }
            }
            fellBack = true
        }

        return Diff(
            goal: normalizedGoal(prompt: prompt, fallback: currentGoal),
            kept: kept,
            added: added,
            removed: removed,
            rationale: Dictionary(
                uniqueKeysWithValues: added.compactMap { instance -> (String, String)? in
                    guard let entry = instance.entry else { return nil }
                    return (instance.moduleID, entry.whenUseful)
                }
            ),
            fellBack: fellBack
        )
    }

    /// The lead sentence and the records are not negotiable: you may reorder the
    /// instruments, never the warning light or the provenance the screen ends in.
    private static func isStructural(_ module: ModuleID) -> Bool {
        module == .verdict || module == .ledgerTail
    }

    /// Drops the newest module in each over-budget slot until the grammar is
    /// satisfied, preferring to keep what the prompt just asked for.
    private static func trimToBudget(
        kept: [ModuleInstance],
        added: [ModuleInstance]
    ) -> (kept: [ModuleInstance], added: [ModuleInstance]) {
        var slotCounts: [DashboardSlot: Int] = [:]
        for instance in added {
            guard let slot = instance.entry?.slot else { continue }
            slotCounts[slot, default: 0] += 1
        }

        var survivingKept: [ModuleInstance] = []
        // Walk the current modules oldest-first and drop the ones whose slot the new
        // arrivals have filled.
        for instance in kept {
            guard let entry = instance.entry else { continue }
            if isStructural(entry.id) {
                survivingKept.append(instance)
                continue
            }
            let used = slotCounts[entry.slot, default: 0]
            if used < entry.slot.budget {
                slotCounts[entry.slot] = used + 1
                survivingKept.append(instance)
            }
        }
        return (survivingKept, added)
    }

    /// The owner's words, normalized. A prompt is what the screen is now for.
    private static func normalizedGoal(prompt: String, fallback: String) -> String {
        var trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        for prefix in ["I want to see ", "I want ", "I'd like to see ", "I'd like ", "Show me "] {
            if trimmed.lowercased().hasPrefix(prefix.lowercased()) {
                trimmed = String(trimmed.dropFirst(prefix.count))
                break
            }
        }
        return trimmed.prefix(1).uppercased() + trimmed.dropFirst()
    }
}
