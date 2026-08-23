import Foundation

/// Which setup questions are still open.
///
/// A gap closes because a record answered it, not because anyone marked it done.
/// That keeps the question and the answer in the same place the rest of the app puts
/// them: the ledger. Answering travels the normal capture → review → confirm path and
/// produces an ordinary confirmed record with its own evidence.
@MainActor
enum DataGapPresentation {

    static func open(for crop: Crop, asOf: Date = Date()) -> [DataGap] {
        guard let spec = DashboardSpecStore.activeSpec(for: crop) else { return [] }
        return open(gaps: spec.dataGaps, crop: crop, activities: crop.activities, asOf: asOf)
    }

    static func open(
        gaps: [DataGap],
        crop: Crop,
        activities: [Activity],
        asOf: Date = Date()
    ) -> [DataGap] {
        let blockIDsByLabel = Dictionary(
            uniqueKeysWithValues: crop.blocks.map { ($0.label.lowercased(), $0.id) }
        )
        return gaps.filter { gap in
            !isAnswered(gap, activities: activities, blockIDsByLabel: blockIDsByLabel)
        }
    }

    /// A gap is answered once a confirmed record of the kind it asked for exists —
    /// scoped to the block when the question named one.
    static func isAnswered(
        _ gap: DataGap,
        activities: [Activity],
        blockIDsByLabel: [String: UUID]
    ) -> Bool {
        let blockID = gap.blockLabel.flatMap { blockIDsByLabel[$0.lowercased()] }
        return activities.contains { activity in
            if let type = gap.activityType, activity.activityType != type { return false }
            if let blockID, activity.blockID != blockID { return false }
            return true
        }
    }

    /// The capture this question opens, so the answer arrives as evidence rather
    /// than as a form field.
    static func prefill(for gap: DataGap, crop: Crop) -> CapturePrefill {
        CapturePrefill(
            cropID: crop.id,
            cropName: crop.name,
            activityType: gap.activityType ?? .observation,
            suggestedText: gap.suggestedText
        )
    }
}
