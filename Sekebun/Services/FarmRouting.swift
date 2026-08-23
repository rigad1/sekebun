import Foundation
import SwiftData

/// The single routing contract for farm-scoped app behavior.
/// A missing or stale selection remains unassigned; fetch order is never a fallback.
enum FarmRouting {
    static let activeFarmStorageKey = "sekebun.active-farm-id"

    static func storedActiveFarmID(from value: String) -> UUID? {
        UUID(uuidString: value)
    }

    static func farmPredicate(activeFarmID: UUID?) -> Predicate<Farm> {
        guard let activeFarmID else { return #Predicate<Farm> { _ in false } }
        return #Predicate<Farm> { $0.id == activeFarmID }
    }

    static func cropPredicate(activeFarmID: UUID?) -> Predicate<Crop> {
        guard let activeFarmID else { return #Predicate<Crop> { _ in false } }
        return #Predicate<Crop> { $0.farmID == activeFarmID }
    }

    static func activityPredicate(activeFarmID: UUID?) -> Predicate<Activity> {
        guard let activeFarmID else { return #Predicate<Activity> { _ in false } }
        return #Predicate<Activity> { $0.farmID == activeFarmID }
    }

    static func inboxDraftPredicate(activeFarmID: UUID?) -> Predicate<ExtractionDraft> {
        guard let activeFarmID else {
            return #Predicate<ExtractionDraft> { $0.proposedFarmID == nil }
        }
        return #Predicate<ExtractionDraft> {
            $0.proposedFarmID == nil || $0.proposedFarmID == activeFarmID
        }
    }

    static func activeFarmID(storedValue: String, farms: [Farm]) -> UUID? {
        guard let storedID = storedActiveFarmID(from: storedValue),
              farms.contains(where: { $0.id == storedID }) else {
            return nil
        }
        return storedID
    }

    static func farm(activeFarmID: UUID?, from farms: [Farm]) -> Farm? {
        guard let activeFarmID else { return nil }
        return farms.first(where: { $0.id == activeFarmID })
    }

    static func crops(activeFarmID: UUID?, from crops: [Crop]) -> [Crop] {
        guard let activeFarmID else { return [] }
        return crops
            .filter { $0.farmID == activeFarmID && $0.type.isSupportedInBeta }
            .sorted {
                if $0.type.presentationOrder != $1.type.presentationOrder {
                    return $0.type.presentationOrder < $1.type.presentationOrder
                }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    /// Review may repair unassigned evidence by asking the owner to choose a farm.
    /// An active farm keeps the picker strictly scoped to that farm.
    static func reviewFarmChoices(activeFarmID: UUID?, from farms: [Farm]) -> [Farm] {
        guard let activeFarmID else { return farms }
        return farms.filter { $0.id == activeFarmID }
    }

    /// Crop choices appear only after an explicit farm choice and may never cross
    /// the active-farm boundary when one is set.
    static func reviewCropChoices(
        activeFarmID: UUID?,
        proposedFarmID: UUID?,
        from crops: [Crop]
    ) -> [Crop] {
        guard let proposedFarmID else { return [] }
        if let activeFarmID, proposedFarmID != activeFarmID { return [] }
        return crops.filter {
            $0.farmID == proposedFarmID && $0.type.isSupportedInBeta
        }
    }

    static func activities(activeFarmID: UUID?, from activities: [Activity]) -> [Activity] {
        guard let activeFarmID else { return [] }
        return activities.filter { $0.farmID == activeFarmID }
    }

    /// Keeps farm-wide records while excluding activity attached to legacy crops.
    static func activities(
        activeFarmID: UUID?,
        from activities: [Activity],
        crops: [Crop]
    ) -> [Activity] {
        let supportedCropIDs = Set(self.crops(activeFarmID: activeFarmID, from: crops).map(\.id))
        return self.activities(activeFarmID: activeFarmID, from: activities).filter { activity in
            guard let cropID = activity.cropID else { return true }
            return supportedCropIDs.contains(cropID)
        }
    }

    /// Unassigned evidence remains visible alongside the selected farm's Inbox.
    static func inboxDrafts(activeFarmID: UUID?, from drafts: [ExtractionDraft]) -> [ExtractionDraft] {
        drafts.filter { draft in
            if let activeFarmID {
                return draft.proposedFarmID == nil || draft.proposedFarmID == activeFarmID
            }
            return draft.proposedFarmID == nil
        }
    }

    /// Unassigned proposals stay visible, while proposals tied to legacy crops do not
    /// enter the normal beta Inbox.
    static func inboxDrafts(
        activeFarmID: UUID?,
        from drafts: [ExtractionDraft],
        crops: [Crop]
    ) -> [ExtractionDraft] {
        let supportedCropIDs = Set(self.crops(activeFarmID: activeFarmID, from: crops).map(\.id))
        return self.inboxDrafts(activeFarmID: activeFarmID, from: drafts).filter { draft in
            guard let cropID = draft.proposedCropID else { return true }
            return supportedCropIDs.contains(cropID)
        }
    }

    /// Blocks that belong to the given crops, in display order. A block whose crop
    /// is out of scope never becomes an extraction destination.
    static func blocks(for crops: [Crop]) -> [Block] {
        let cropIDs = Set(crops.map(\.id))
        return crops
            .flatMap(\.blocks)
            .filter { cropIDs.contains($0.cropID) }
            .sorted {
                if $0.cropID != $1.cropID {
                    return $0.displayOrder < $1.displayOrder
                }
                if $0.displayOrder != $1.displayOrder {
                    return $0.displayOrder < $1.displayOrder
                }
                return $0.label.localizedStandardCompare($1.label) == .orderedAscending
            }
    }

    /// Block choices for Review, strictly scoped to one crop. No crop, no blocks —
    /// the same rule the crop picker applies against the farm.
    static func reviewBlockChoices(
        proposedCropID: UUID?,
        from crops: [Crop]
    ) -> [Block] {
        guard let proposedCropID,
              let crop = crops.first(where: { $0.id == proposedCropID })
        else { return [] }
        return blocks(for: [crop])
    }

    static func destination(
        activeFarmID: UUID?,
        farms: [Farm],
        crops: [Crop]
    ) -> ExtractionDestination? {
        guard let farm = farm(activeFarmID: activeFarmID, from: farms) else { return nil }
        let scopedCrops = self.crops(activeFarmID: farm.id, from: crops)
        return ExtractionDestination(
            farmID: farm.id,
            farmName: farm.name,
            crops: scopedCrops.map { ($0.id, $0.name, $0.type, $0.displayBlockLabel) },
            blocks: blocks(for: scopedCrops).map {
                ExtractionDestination.BlockChoice(
                    id: $0.id,
                    cropID: $0.cropID,
                    label: $0.label,
                    areaHa: $0.areaHa
                )
            }
        )
    }
}
