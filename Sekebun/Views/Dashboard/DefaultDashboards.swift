import Foundation

/// The composition each crop opens with before anyone tunes it.
///
/// These templates are the compiler's fallback when there is no key, no network, or
/// a proposal that fails validation — and they are also its prior. Live AI mainly
/// earns its keep on block parsing, baselines, program targets, and gap detection;
/// the shape of a sensible screen is already known.
enum DefaultDashboards {

    @MainActor
    static func modules(for crop: Crop) -> [ModuleInstance] {
        modules(
            cropType: crop.type,
            stage: crop.currentStage,
            hasProgram: crop.programs.contains { !$0.isArchived },
            hasBlocks: !crop.blocks.isEmpty
        )
    }

    static func modules(
        cropType: CropType,
        stage: CropStage,
        hasProgram: Bool = false,
        hasBlocks: Bool = false
    ) -> [ModuleInstance] {
        switch cropType {
        case .sawit:
            // A program is what makes a palm block a *project* rather than an
            // estate: it is the signal that the replant screen is the right one.
            return hasProgram ? palmReplant : producingPalm
        case .durian:
            return stage == .preparation || stage == .growing
                ? durianEstablishment
                : producingPalm
        case .kopi, .padi:
            // Legacy crops are out of beta scope and keep their legacy screen.
            return []
        }
    }

    /// A producing estate: is it paying, is the next round late, what happened.
    static let producingPalm: [ModuleInstance] = [
        ModuleInstance(.verdict),
        ModuleInstance(.moneyInstrument),
        ModuleInstance(.harvestRounds),
        ModuleInstance(.ledgerTail)
    ]

    /// A palm block under a replant: where the land stands, whether the plan is on
    /// pace, and whether the trees still standing pay for the clearing.
    ///
    /// The plan's sketch of this template also listed the cost breakdown, which would
    /// put three instruments on one screen and break the §5 budget of two. The
    /// grammar wins: the bridge already carries program spend and the board already
    /// carries cost per block, so the breakdown is the one that goes.
    static let palmReplant: [ModuleInstance] = [
        ModuleInstance(.verdict),
        ModuleInstance(.attention),
        ModuleInstance(.programProgress),
        ModuleInstance(.cashflowBridge),
        ModuleInstance(.blockBoard),
        ModuleInstance(.ledgerTail)
    ]

    /// Durian before first fruit: no revenue to chart, so the screen is about how far
    /// along the investment is, where the money goes, and what the field reports.
    static let durianEstablishment: [ModuleInstance] = [
        ModuleInstance(.verdict),
        ModuleInstance(.attention),
        ModuleInstance(.costBreakdown),
        ModuleInstance(.observationSeasonality),
        ModuleInstance(.milestone),
        ModuleInstance(.pestWatch),
        ModuleInstance(.ledgerTail)
    ]
}
