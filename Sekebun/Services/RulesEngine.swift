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
        let relevant = activities.filter { $0.date <= asOf }
        var output: [AttentionItem] = []

        for crop in crops {
            let cropActivities = relevant
                .filter { $0.cropID == crop.id }
                .sorted { $0.date > $1.date }

            if let unpaid = cropActivities.first(where: isUnpaidSale),
               !hasLaterPaymentConfirmation(for: unpaid, in: cropActivities) {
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

    private static func isUnpaidSale(_ activity: Activity) -> Bool {
        guard activity.activityType == .sell else { return false }
        let normalized = activity.notes?.lowercased() ?? ""
        return [
            "belum masuk",
            "belum diterima",
            "masih tertunda",
            "payment pending"
        ].contains(where: normalized.contains)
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
                detail: "The synthetic agronomy check marks the next fertilizer round as due for the 60 ha operation.",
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
                detail: "The synthetic flower-health check calls for targeted pruning before fruit set.",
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
        return "Rp\(formatIDR(total)) remains unconfirmed from the latest sale."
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

    private static func formatIDR(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        formatter.locale = Locale(identifier: "id_ID")
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
