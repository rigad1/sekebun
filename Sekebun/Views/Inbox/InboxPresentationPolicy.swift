import Foundation

enum InboxDraftSection: Equatable {
    case pending
    case confirmed
    case attention
    case duplicate
    case filed
}

enum InboxPresentationGroup: Equatable {
    case decision
    case exception
    case resolved
}

/// Inbox membership derives only from persisted draft status, never from fetch
/// order or view state, so a row cannot drift from the record it represents.
enum InboxPresentationPolicy {
    static func section(for status: DraftStatus) -> InboxDraftSection? {
        switch status {
        case .pending: .pending
        case .confirmed: .confirmed
        case .failed: .attention
        case .duplicate: .duplicate
        case .filed: .filed
        case .discarded: nil
        }
    }

    static func presentationGroup(for status: DraftStatus) -> InboxPresentationGroup? {
        switch status {
        case .pending, .failed: .decision
        case .duplicate: .exception
        case .confirmed, .filed: .resolved
        case .discarded: nil
        }
    }

    static func targetDraftID(
        for event: ConfirmationCascadeEvent,
        activeFarmID: UUID?,
        visibleConfirmedDraftIDs: Set<UUID>
    ) -> UUID? {
        guard
            event.origin == .inbox,
            event.belongs(to: activeFarmID),
            visibleConfirmedDraftIDs.contains(event.draftID)
        else { return nil }
        return event.draftID
    }
}
