import Foundation

enum AttentionSeverity: Int, Comparable, Sendable {
    case info
    case warning
    case urgent

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum AttentionReason: String, Sendable {
    case receivable
    case lowConfidence
    case staleEvidence
    case fertilizerDue
    case pruningDue

    // MARK: Goal-aware
    //
    // A dashboard's goal registers the rules that argue toward it. All of these are
    // pure functions over confirmed data, and each keeps the same contract as the
    // rules above: a plain-language reason, a link to its records, and an action
    // that routes through capture and review.
    case programPace
    case rotationGap
    case treatmentFollowUp
    case costAnomaly
    case observationSpike
    case baselineMissing
    /// The records imply the screen should change shape. Never auto-applied — it
    /// prefills the tune sheet and the owner decides.
    case stageTransition
}

extension AttentionReason {
    var symbolName: String {
        switch self {
        case .receivable: "banknote"
        case .lowConfidence: "questionmark.circle"
        case .staleEvidence: "clock"
        case .fertilizerDue: "drop"
        case .pruningDue: "scissors"
        case .programPace: "calendar.badge.exclamationmark"
        case .rotationGap: "basket"
        case .treatmentFollowUp: "cross.case"
        case .costAnomaly: "chart.line.uptrend.xyaxis"
        case .observationSpike: "eye.trianglebadge.exclamationmark"
        case .baselineMissing: "square.dashed"
        case .stageTransition: "arrow.triangle.branch"
        }
    }

    /// Whether this item is an offer to reshape the screen rather than a field
    /// action. The dashboard routes these to the tune sheet, never to capture.
    var opensTuneSheet: Bool { self == .stageTransition || self == .baselineMissing }
}

struct AttentionItem: Identifiable, Equatable, Sendable {
    let id: String
    let cropID: UUID
    let cropName: String
    let reason: AttentionReason
    let severity: AttentionSeverity
    let title: String
    let detail: String
    let evidenceDate: Date?
}

/// Pure deterministic rules for the Today screen's “Needs attention” section.
/// Rules derive only from persisted evidence; they never invent observed facts.
enum RulesEngine {
    static func needsAttention(
        activities: [Activity],
        crops: [Crop],
        asOf: Date
    ) -> [AttentionItem] {
        let supportedCrops = crops.filter { $0.type.isSupportedInBeta }
        let supportedCropIDs = Set(supportedCrops.map(\.id))
        let relevant = activities.filter { activity in
            guard activity.date <= asOf else { return false }
            guard let cropID = activity.cropID else { return true }
            return supportedCropIDs.contains(cropID)
        }
        var output: [AttentionItem] = []

        for crop in supportedCrops {
            let cropActivities = relevant
                .filter { $0.cropID == crop.id }
                .sorted { $0.date > $1.date }

            if let unpaid = outstandingReceivable(for: cropActivities) {
                output.append(
                    AttentionItem(
                        id: "receivable-\(unpaid.id.uuidString)",
                        cropID: crop.id,
                        cropName: crop.name,
                        reason: .receivable,
                        severity: .urgent,
                        title: "Follow up outstanding payment",
                        detail: receivableDetail(for: unpaid),
                        evidenceDate: unpaid.date
                    )
                )
            }

            if let operational = operationalAction(for: crop, in: cropActivities) {
                output.append(operational)
            }

            if let uncertain = cropActivities.first(where: { $0.confidence == .low }) {
                output.append(
                    AttentionItem(
                        id: "confidence-\(uncertain.id.uuidString)",
                        cropID: crop.id,
                        cropName: crop.name,
                        reason: .lowConfidence,
                        severity: .warning,
                        title: "Confirm field observation",
                        detail: "The latest uncertain report needs a photo or owner confirmation.",
                        evidenceDate: uncertain.date
                    )
                )
            }

            let freshnessLimit = freshnessLimitDays(for: crop.type)
            let latestEvidenceDate = cropActivities.first?.date
            let age = latestEvidenceDate.map { daysBetween($0, asOf) } ?? Int.max
            if age > freshnessLimit {
                output.append(
                    AttentionItem(
                        id: "freshness-\(crop.id.uuidString)",
                        cropID: crop.id,
                        cropName: crop.name,
                        reason: .staleEvidence,
                        severity: .warning,
                        title: "Request fresh field evidence",
                        detail: age == Int.max
                            ? "No field evidence is available."
                            : "Last evidence is \(age) days old; target is \(freshnessLimit) days.",
                        evidenceDate: latestEvidenceDate
                    )
                )
            }
        }

        return output.sorted {
            if $0.severity != $1.severity { return $0.severity > $1.severity }
            if $0.evidenceDate != $1.evidenceDate {
                return ($0.evidenceDate ?? .distantPast) > ($1.evidenceDate ?? .distantPast)
            }
            return $0.id < $1.id
        }
    }

    /// Returns the latest still-unconfirmed sale for each supported crop.
    /// Kept public so reporting can show the same receivable total as Today.
    static func outstandingReceivableActivities(
        activities: [Activity],
        crops: [Crop],
        asOf: Date
    ) -> [Activity] {
        let supportedCrops = crops.filter { $0.type.isSupportedInBeta }
        let supportedCropIDs = Set(supportedCrops.map(\.id))
        return supportedCrops.compactMap { crop in
            let cropActivities = activities
                .filter { activity in
                    activity.date <= asOf && activity.cropID == crop.id && supportedCropIDs.contains(crop.id)
                }
                .sorted { $0.date > $1.date }
            return outstandingReceivable(for: cropActivities)
        }
    }

    private static func isUnpaidSale(_ activity: Activity) -> Bool {
        guard activity.activityType == .sell else { return false }
        if let paymentState = activity.paymentState {
            return paymentState != .paid
        }
        let normalized = activity.notes?.lowercased() ?? ""
        return [
            "belum masuk",
            "belum diterima",
            "masih tertunda",
            "payment pending"
        ].contains(where: normalized.contains)
    }

    private static func outstandingReceivable(for activities: [Activity]) -> Activity? {
        guard let unpaid = activities.first(where: isUnpaidSale),
              !hasLaterPaymentConfirmation(for: unpaid, in: activities)
        else { return nil }
        return unpaid
    }

    private static func operationalAction(for crop: Crop, in activities: [Activity]) -> AttentionItem? {
        switch crop.type {
        case .sawit:
            guard let evidence = activities.first(where: {
                ($0.notes?.lowercased() ?? "").contains("pemupukan putaran berikutnya diperlukan")
            }) else { return nil }
            return AttentionItem(
                id: "fertilizer-due-\(evidence.id.uuidString)",
                cropID: crop.id,
                cropName: crop.name,
                reason: .fertilizerDue,
                severity: .warning,
                title: "Fertilizer required for oil palm",
                detail: "A leaf check marks the next fertilizer round as due for the 60 ha operation.",
                evidenceDate: evidence.date
            )
        case .durian:
            guard let evidence = activities.first(where: {
                ($0.notes?.lowercased() ?? "").contains("pemangkasan selektif diperlukan")
            }) else { return nil }
            return AttentionItem(
                id: "pruning-due-\(evidence.id.uuidString)",
                cropID: crop.id,
                cropName: crop.name,
                reason: .pruningDue,
                severity: .warning,
                title: "Pruning required for durian",
                detail: "A flower-health check calls for targeted pruning before fruit set.",
                evidenceDate: evidence.date
            )
        case .kopi, .padi:
            return nil
        }
    }

    private static func hasLaterPaymentConfirmation(for sale: Activity, in activities: [Activity]) -> Bool {
        activities.contains { activity in
            guard activity.activityType == .transferMoney, activity.date >= sale.date else { return false }
            let normalized = activity.notes?.lowercased() ?? ""
            return ["payment received", "sale paid", "paid", "received"].contains(where: normalized.contains)
        }
    }

    private static func receivableDetail(for activity: Activity) -> String {
        guard let total = activity.totalValue else {
            return "A sale is recorded but payment is still unconfirmed."
        }
        return "\(SekebunFormatters.money(total)) remains unconfirmed from the latest sale."
    }

    private static func freshnessLimitDays(for crop: CropType) -> Int {
        switch crop {
        case .sawit: 3
        case .kopi: 5
        case .padi: 5
        case .durian: 7
        }
    }

    private static func daysBetween(_ earlier: Date, _ later: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: earlier),
            to: calendar.startOfDay(for: later)
        ).day ?? 0
    }

}
