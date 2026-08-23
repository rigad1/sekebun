import Foundation
import SwiftData

/// Turns a confirmed scaffold proposal into a farm, in one transaction.
///
/// Nothing here is a special write path. Baselines become **ordinary confirmed
/// activities** whose source evidence is the prompt itself, so tapping a number on
/// the new dashboard reaches its records and then the owner's own words — provenance
/// holds with no new machinery. If any part fails, the whole thing rolls back: a
/// half-created farm is worse than none.
@MainActor
enum FarmScaffoldApplier {

    struct Result {
        let farm: Farm
        let crops: [Crop]
        let blocks: [Block]
        let program: Program?
        let baselineActivities: [Activity]
        let spec: DashboardSpec
    }

    @discardableResult
    static func apply(
        _ proposal: FarmScaffoldProposal,
        in context: ModelContext,
        at date: Date = Date()
    ) throws -> Result {
        // Validate before writing anything: an invalid composition must never reach
        // the store, and a scaffold that would create one is a scaffold to refuse.
        let blockLabelsByRef = Dictionary(uniqueKeysWithValues: proposal.blocks.map { ($0.id, $0.label) })
        _ = blockLabelsByRef

        do {
            let farm = Farm(
                name: proposal.farmName,
                location: proposal.location ?? "",
                createdAt: date
            )
            context.insert(farm)

            // The prompt is source evidence, kept immutably like any other input.
            let evidence = SourceEvidence(
                kind: .text,
                channel: .app,
                rawText: proposal.prompt,
                capturedAt: date,
                receivedAt: date,
                contentFingerprint: "scaffold-\(farm.id.uuidString)"
            )
            context.insert(evidence)

            var crops: [Crop] = []
            var blocks: [Block] = []
            var blocksByRef: [UUID: Block] = [:]
            var cropsByRef: [UUID: Crop] = [:]

            for proposedCrop in proposal.crops {
                let crop = Crop(
                    farm: farm,
                    name: proposedCrop.name,
                    type: proposedCrop.type,
                    areaHa: proposedCrop.areaHa,
                    treeCount: proposedCrop.treeCount,
                    currentStage: proposedCrop.stage,
                    blockLabel: blockLabelSummary(for: proposedCrop, in: proposal),
                    estimatedHarvestDate: proposedCrop.estimatedHarvestDate,
                    createdAt: date
                )
                context.insert(crop)
                crops.append(crop)
                cropsByRef[proposedCrop.id] = crop

                for (index, proposedBlock) in proposal.blocks(for: proposedCrop).enumerated() {
                    let block = Block(
                        crop: crop,
                        label: proposedBlock.label,
                        areaHa: proposedBlock.areaHa,
                        displayOrder: index,
                        createdAt: date
                    )
                    context.insert(block)
                    blocks.append(block)
                    blocksByRef[proposedBlock.id] = block
                }
            }

            guard let primaryCrop = crops.first, let primaryProposedCrop = proposal.crops.first else {
                throw FarmScaffoldError.noCrop
            }

            var program: Program?
            if let proposedProgram = proposal.program {
                let created = Program(
                    crop: primaryCrop,
                    name: proposedProgram.name,
                    kind: proposedProgram.kind,
                    startDate: proposedProgram.startDate,
                    endDate: proposedProgram.endDate,
                    targets: proposedProgram.targets,
                    createdAt: date
                )
                context.insert(created)
                program = created
            }

            // Baselines travel the normal confirmation path, guards and all.
            var baselineActivities: [Activity] = []
            for baseline in proposal.baselines {
                guard let block = blocksByRef[baseline.blockRef],
                      let crop = crops.first(where: { $0.id == block.cropID })
                else { continue }
                let activityType: ActivityType = baseline.metric == ProgramTarget.Metric.replantedHa.rawValue
                    ? .plant
                    : .clearLand
                let draft = ExtractionDraft(
                    evidence: evidence,
                    proposedFarmID: farm.id,
                    proposedCropID: crop.id,
                    proposedBlockID: block.id,
                    proposedActivityType: activityType,
                    proposedDate: date,
                    proposedQuantity: baseline.value,
                    proposedUnit: "ha",
                    proposedNotes: "Baseline — owner stated at setup: \(baseline.quotedSpan)",
                    confidence: .manual
                )
                context.insert(draft)
                baselineActivities.append(
                    try Activity.confirm(
                        draft: draft,
                        in: context,
                        confirmedAt: date,
                        saveChanges: false
                    )
                )
            }

            let modules = proposal.dashboard.modules
            let errors = DashboardValidator.validate(
                modules,
                context: DashboardValidationContext(blockIDs: Set(blocks.map(\.id)))
            )
            guard errors.isEmpty else {
                throw FarmScaffoldError.invalidDashboard(errors)
            }

            let spec = DashboardSpec(
                crop: primaryCrop,
                goal: proposal.dashboard.goal,
                modules: modules,
                source: .prompt,
                summary: "Created from the setup prompt",
                createdAt: date
            )
            // The compiler already excluded anything the prompt answered, so the
            // gaps travel through unchanged — one place decides what is still open.
            _ = primaryProposedCrop
            spec.applyDataGaps(proposal.dataGaps)
            context.insert(spec)

            try context.save()

            return Result(
                farm: farm,
                crops: crops,
                blocks: blocks,
                program: program,
                baselineActivities: baselineActivities,
                spec: spec
            )
        } catch {
            context.rollback()
            throw error
        }
    }

    /// `Crop.blockLabel` is legacy display only. It summarizes the zones so older
    /// chrome keeps reading sensibly while new UI reads `blocks`.
    private static func blockLabelSummary(
        for crop: ScaffoldCrop,
        in proposal: FarmScaffoldProposal
    ) -> String {
        let labels = proposal.blocks(for: crop).map(\.label)
        switch labels.count {
        case 0: return crop.name
        case 1: return "Block \(labels[0])"
        case 2: return "Block \(labels[0]) & \(labels[1])"
        default: return "Block \(labels.first!)–\(labels.last!)"
        }
    }
}

enum FarmScaffoldError: LocalizedError {
    case noCrop
    case invalidDashboard([DashboardValidationError])

    var errorDescription: String? {
        switch self {
        case .noCrop:
            "A farm needs at least one crop."
        case .invalidDashboard(let errors):
            errors.first.map(\.description) ?? "The proposed dashboard is not valid."
        }
    }
}
