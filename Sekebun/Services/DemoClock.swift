import Foundation

/// Keeps deterministic fixture generation anchored while allowing newly confirmed
/// records to participate in live dashboard rules after the fixture cut-off.
@MainActor
enum DemoClock {
    static var asOf: Date {
        max(CP1Fixtures.asOfDate, Date())
    }
}

struct ConfirmationCascadeEvent: Sendable, Equatable {
    enum Origin: Sendable, Equatable {
        case capture
        case inbox
    }

    let activityID: UUID
    let draftID: UUID
    let farmID: UUID
    let farmName: String
    let cropID: UUID?
    let cropName: String
    let cropType: CropType?
    let activityType: ActivityType
    let amount: Int?
    let month: Date
    let origin: Origin

    func belongs(to activeFarmID: UUID?) -> Bool {
        farmID == activeFarmID
    }

    var receiptMessage: String {
        let destination = cropID == nil
            ? "\(farmName) (farm-wide)"
            : "\(cropName) at \(farmName)"
        let amountContext = amount.flatMap { value in
            guard value > 0 else { return nil }
            let exactAmount = value.formatted(
                .number.grouping(.automatic).locale(Locale(identifier: "en_US"))
            )
            return " · Rp \(exactAmount)"
        } ?? ""
        return "\(activityType.displayName) saved to \(destination).\(amountContext)"
    }
}

extension Notification.Name {
    static let sekebunActivityConfirmed = Notification.Name("com.example.sekebun.activity-confirmed")
}

enum ConfirmationCascadeCenter {
    static let eventKey = "event"

    @MainActor
    static func post(_ event: ConfirmationCascadeEvent) {
        NotificationCenter.default.post(
            name: .sekebunActivityConfirmed,
            object: nil,
            userInfo: [eventKey: event]
        )
    }

    @MainActor
    @discardableResult
    static func postIfNew(
        _ event: ConfirmationCascadeEvent,
        wasAlreadyConfirmed: Bool
    ) -> Bool {
        guard !wasAlreadyConfirmed else { return false }
        post(event)
        return true
    }

    static func event(from notification: Notification) -> ConfirmationCascadeEvent? {
        notification.userInfo?[eventKey] as? ConfirmationCascadeEvent
    }
}

struct ConfirmationFailurePresentation: Equatable {
    let message: String
    let emitsSuccessFeedback: Bool

    static func make(error: Error) -> ConfirmationFailurePresentation {
        ConfirmationFailurePresentation(
            message: error.localizedDescription,
            emitsSuccessFeedback: false
        )
    }
}
