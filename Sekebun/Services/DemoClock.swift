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
    let activityID: UUID
    let draftID: UUID
    let cropID: UUID?
    let cropName: String
    let cropType: CropType?
    let amount: Int?
    let month: Date

    var toastMessage: String? {
        guard let amount, amount > 0 else { return nil }
        let exactAmount = amount.formatted(
            .number.grouping(.automatic).locale(Locale(identifier: "en_US"))
        )
        return "Rp \(exactAmount) added to \(Self.monthFormatter.string(from: month)) · \(cropName)"
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "MMMM"
        return formatter
    }()
}

extension Notification.Name {
    static let sekebunActivitySaved = Notification.Name("com.example.sekebun.activity-saved")
    static let sekebunActivityConfirmed = Notification.Name("com.example.sekebun.activity-confirmed")
}

enum ConfirmationCascadeCenter {
    static let eventKey = "event"

    @MainActor
    static func prepare(_ event: ConfirmationCascadeEvent) {
        NotificationCenter.default.post(
            name: .sekebunActivitySaved,
            object: nil,
            userInfo: [eventKey: event]
        )
    }

    @MainActor
    static func post(_ event: ConfirmationCascadeEvent) {
        NotificationCenter.default.post(
            name: .sekebunActivityConfirmed,
            object: nil,
            userInfo: [eventKey: event]
        )
    }

    static func event(from notification: Notification) -> ConfirmationCascadeEvent? {
        notification.userInfo?[eventKey] as? ConfirmationCascadeEvent
    }
}
