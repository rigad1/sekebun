import Foundation
import SwiftData

/// Deletes every synthetic demo record when the owner leaves demo mode.
///
/// This is the one destructive path the app performs without a per-record confirm:
/// Design rule 4 of Slice B makes the demo-to-owner switch itself the confirmation,
/// and requires it to name what is destroyed before it runs (the caller is
/// responsible for that dialog; see `Sekebun/Views/Shell/AppShellView.swift`).
/// Farms cascade-delete their crops, blocks, programs, dashboard specs, and
/// farm-owned activities. Synthetic evidence not yet attached to a farm — an
/// unconfirmed demo inbox item — is deleted directly, which cascades to its drafts.
@MainActor
enum DemoDataEraser {
    /// A count of what a switch to owner mode is about to destroy, for the
    /// confirmation dialog to name explicitly rather than asking for blind trust.
    struct Summary {
        let farmCount: Int
        let cropCount: Int
        let activityCount: Int

        var isEmpty: Bool { farmCount == 0 && cropCount == 0 && activityCount == 0 }
    }

    static func summary(in context: ModelContext) throws -> Summary {
        Summary(
            farmCount: try context.fetch(FetchDescriptor<Farm>()).filter(\.isSynthetic).count,
            cropCount: try context.fetch(FetchDescriptor<Crop>()).filter(\.isSynthetic).count,
            activityCount: try context.fetch(FetchDescriptor<Activity>()).filter(\.isSynthetic).count
        )
    }

    static func eraseAll(in context: ModelContext) throws {
        let farms = try context.fetch(FetchDescriptor<Farm>()).filter(\.isSynthetic)
        farms.forEach(context.delete)

        let evidence = try context.fetch(FetchDescriptor<SourceEvidence>()).filter(\.isSynthetic)
        evidence.forEach(context.delete)

        // Belt and braces: a synthetic draft whose evidence was, for any reason, not
        // itself marked synthetic would otherwise survive the two deletions above.
        let drafts = try context.fetch(FetchDescriptor<ExtractionDraft>()).filter(\.isSynthetic)
        drafts.forEach(context.delete)

        try context.save()
    }
}
