import Foundation

/// The one registry of dashboard modules.
///
/// Everything a compiled dashboard can contain is listed here. A prompt selects,
/// configures, and orders these entries; it never invents one. A `moduleID` that
/// does not resolve in this catalog fails validation before the owner ever sees a
/// proposal.
enum ModuleCatalog {

    static let entries: [DashboardModuleEntry] = [
        DashboardModuleEntry(
            id: .verdict,
            name: "Verdict",
            sizeClass: .lead,
            slot: .lead,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "No confirmed records yet — capture the first field update and the verdict writes itself.",
            whenUseful: "Always. The screen opens on the one sentence the owner needs.",
            cropHints: [],
            stageHints: [],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .attention,
            name: "Attention",
            sizeClass: .rows,
            slot: .attention,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "Nothing outstanding.",
            whenUseful: "Always. The next decisions, with the reason behind each.",
            cropHints: [],
            stageHints: [],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .seasonBand,
            name: "Season",
            sizeClass: .band,
            slot: .band,
            configSchema: [],
            dataRequirements: [],
            emptyState: "Where the crop sits in its year.",
            whenUseful: "When the crop's year has a shape the owner plans against.",
            cropHints: [],
            stageHints: [],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .moneyInstrument,
            name: "Money instrument",
            sizeClass: .instrument,
            slot: .instrument,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "No recorded months yet — sales and costs will draw this chart.",
            whenUseful: "When the crop already earns and spends, and the question is whether it pays.",
            cropHints: [.sawit],
            stageHints: [.harvest, .fruiting, .offSeason],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .harvestRounds,
            name: "Harvest rounds",
            sizeClass: .rows,
            slot: .rows,
            configSchema: [],
            dataRequirements: [.harvestRecords],
            emptyState: "Not enough rounds recorded yet to show a cadence.",
            whenUseful: "When the crop is cut on a repeating round rather than by calendar month.",
            cropHints: [.sawit],
            stageHints: [.harvest, .fruiting],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .blockBoard,
            name: "Block board",
            sizeClass: .board,
            slot: .board,
            configSchema: [],
            dataRequirements: [.blocks],
            emptyState: "This crop has no blocks yet — describe how the land is zoned and the board fills in.",
            whenUseful: "When work happens block by block: clearing, replanting, or a rotation the owner tracks by zone.",
            cropHints: [.sawit],
            stageHints: [.preparation, .growing, .harvest],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .observationSeasonality,
            name: "Observation seasonality",
            sizeClass: .board,
            slot: .board,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "No categorised observations yet — field notes about pests, disease, or rain build this pattern.",
            whenUseful: "When the owner wants to see which months bring which trouble, year over year.",
            cropHints: [],
            stageHints: [],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .programProgress,
            name: "Program progress",
            sizeClass: .instrument,
            slot: .instrument,
            configSchema: [],
            dataRequirements: [.blocks, .confirmedActivities],
            emptyState: "No multi-year program set for this crop yet.",
            whenUseful: "When the crop is under a multi-period plan — a replant over several years, an establishment schedule.",
            cropHints: [.sawit],
            stageHints: [.preparation, .growing],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .cashflowBridge,
            name: "Cashflow bridge",
            sizeClass: .instrument,
            slot: .instrument,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "No program income or spend recorded yet.",
            whenUseful: "When production is meant to pay for a program — the old trees funding the clearing.",
            cropHints: [.sawit],
            stageHints: [.preparation, .growing, .harvest],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .costBreakdown,
            name: "Cost breakdown",
            sizeClass: .instrument,
            slot: .instrument,
            configSchema: [],
            dataRequirements: [.costRecords],
            emptyState: "No costs recorded yet — purchases and field work will fill this in by category.",
            whenUseful: "Whenever cost control is the question, especially before a crop earns anything.",
            cropHints: [],
            stageHints: [],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .milestone,
            name: "Milestone",
            sizeClass: .strip,
            slot: .strip,
            configSchema: [],
            dataRequirements: [.estimatedHarvestDate],
            emptyState: "No first-harvest estimate recorded yet — say when the crop is expected to produce.",
            whenUseful: "When a crop is years from producing and the question is how far along the investment is.",
            cropHints: [.durian],
            stageHints: [.preparation, .growing],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .pestWatch,
            name: "Pest & disease watch",
            sizeClass: .rows,
            slot: .rows,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "Nothing on the watchlist — pest and disease observations appear here with their treatments.",
            whenUseful: "When the owner treats what the field reports and wants the loop closed.",
            cropHints: [.durian],
            stageHints: [],
            isProposable: true
        ),
        DashboardModuleEntry(
            id: .ledgerTail,
            name: "Records",
            sizeClass: .rows,
            slot: .ledgerTail,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "No field updates yet.",
            whenUseful: "Always last. Every screen ends in the records it was computed from.",
            cropHints: [],
            stageHints: [],
            isProposable: true
        ),

        // MARK: Transitional
        //
        // Durian's establishment screen as it stands today, registered so the
        // catalog can render it unchanged. Not proposable: CP-C replaces these
        // with the generalized `milestone` and `costBreakdown` modules.
        DashboardModuleEntry(
            id: .durianJourney,
            name: "Investment journey",
            // A band, not a strip: it carries no figure of its own, only where the
            // investment sits in its own timeline — the same role the season band plays.
            sizeClass: .band,
            slot: .band,
            configSchema: [],
            dataRequirements: [.confirmedActivities, .estimatedHarvestDate],
            emptyState: "No first-harvest estimate has been recorded for this block yet.",
            whenUseful: "Superseded by the milestone module.",
            cropHints: [.durian],
            stageHints: [.growing],
            isProposable: false
        ),
        DashboardModuleEntry(
            id: .durianCosts,
            name: "Cost categories",
            sizeClass: .instrument,
            slot: .instrument,
            configSchema: [],
            dataRequirements: [.costRecords],
            emptyState: "No investment cost recorded in the last 12 months.",
            whenUseful: "Superseded by the cost breakdown module.",
            cropHints: [.durian],
            stageHints: [.growing],
            isProposable: false
        ),
        DashboardModuleEntry(
            id: .durianInvestment,
            name: "Investment & tree health",
            sizeClass: .board,
            slot: .board,
            configSchema: [],
            dataRequirements: [.confirmedActivities],
            emptyState: "Nothing invested yet.",
            whenUseful: "Superseded by the milestone module.",
            cropHints: [.durian],
            stageHints: [.growing],
            isProposable: false
        )
    ]

    private static let byID: [ModuleID: DashboardModuleEntry] = Dictionary(
        uniqueKeysWithValues: entries.map { ($0.id, $0) }
    )

    static func entry(for id: ModuleID) -> DashboardModuleEntry? { byID[id] }

    static func entry(forRawID rawID: String) -> DashboardModuleEntry? {
        ModuleID(rawValue: rawID).flatMap(entry(for:))
    }

    /// Entries a prompt or the tune sheet may offer. Transitional entries render
    /// but are never on the menu.
    static var proposable: [DashboardModuleEntry] {
        entries.filter(\.isProposable)
    }

    /// Modules sorted into the fixed slot order. The renderer calls this, so even a
    /// degenerate spec — hand-edited, or from an older build — lands as a designed
    /// composition rather than in whatever order it was written.
    static func ordered(_ instances: [ModuleInstance]) -> [ModuleInstance] {
        instances
            .enumerated()
            .filter { $0.element.entry != nil }
            .sorted { left, right in
                let leftSlot = left.element.entry!.slot
                let rightSlot = right.element.entry!.slot
                if leftSlot != rightSlot { return leftSlot < rightSlot }
                return left.offset < right.offset
            }
            .map(\.element)
    }
}
