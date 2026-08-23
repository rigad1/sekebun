import SwiftUI

/// Everything the modules on one crop's dashboard read, computed once.
///
/// Modules never fetch. They are handed a context built from **confirmed records
/// only**, so two modules on the same screen cannot disagree about the same fact,
/// and no module can quietly compute from a draft.
struct CropDashboardContext {
    let crop: Crop
    let activities: [Activity]
    let blocks: [Block]
    let ledgers: [CropMonthLedger]
    let cadence: HarvestCadence
    let attention: [AttentionItem]
    let actions: [AttentionAction]
    let asOf: Date

    var tint: Color { crop.type.accentColor }

    /// The eight most recent records — the ledger tail, and the freshness source
    /// for the header.
    var recentActivities: [Activity] {
        Array(activities.sorted { $0.date > $1.date }.prefix(8))
    }

    var latestRecordDate: Date? { activities.map(\.date).max() }

    /// The single next step for this crop, as the header reports it.
    var nextAction: AttentionAction? {
        AttentionPresentation.next(for: crop.id, in: actions)
    }

    @MainActor
    static func make(crop: Crop) -> CropDashboardContext {
        make(crop: crop, asOf: DemoClock.asOf)
    }

    @MainActor
    static func make(crop: Crop, asOf: Date) -> CropDashboardContext {
        let activities = crop.activities
        let blocks = crop.blocks.sorted {
            if $0.displayOrder != $1.displayOrder { return $0.displayOrder < $1.displayOrder }
            return $0.label.localizedStandardCompare($1.label) == .orderedAscending
        }
        let spec = DashboardSpecStore.activeSpec(for: crop)
        // The farm-wide rules plus the ones this dashboard's goal registers. Both
        // are pure over confirmed records, and both route to the same review path.
        let attention = RulesEngine.needsAttention(
            activities: activities,
            crops: [crop],
            asOf: asOf
        ) + GoalAwareRules.items(
            GoalAwareInput(
                cropID: crop.id,
                cropName: crop.name,
                cropType: crop.type,
                stage: crop.currentStage,
                goal: DashboardSpecStore.goal(for: crop),
                activities: activities,
                blocks: blocks,
                program: ProgramPresentation.activeProgram(for: crop, asOf: asOf),
                placedModules: Set(DashboardSpecStore.modules(for: crop).map(\.moduleID)),
                openGapCount: DataGapPresentation.open(for: crop, asOf: asOf).count,
                specCreatedAt: spec?.createdAt
            ),
            asOf: asOf
        )
        return CropDashboardContext(
            crop: crop,
            activities: activities,
            blocks: blocks,
            ledgers: CropLedgerPresentation.monthLedgers(
                crop: crop,
                activities: activities,
                attention: attention,
                asOf: asOf
            ),
            cadence: CropLedgerPresentation.harvestCadence(
                crop: crop,
                activities: activities,
                asOf: asOf
            ),
            attention: attention,
            actions: AttentionPresentation.actions(
                items: attention,
                activities: activities,
                asOf: asOf
            ),
            asOf: asOf
        )
    }
}
