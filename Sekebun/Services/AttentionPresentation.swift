import Foundation

/// One presentation of an outstanding decision, shared by Today and the Farm tab.
///
/// The rules engine decides *what* needs attention; this decides how it reads. Both
/// screens render the same sentence for the same item, so the farm never appears to
/// be reporting two different things.
struct AttentionAction: Identifiable, Equatable {
    let id: String
    let cropID: UUID?
    let cropName: String
    let severity: AttentionSeverity
    let symbolName: String
    /// The headline form, used when this action leads a screen and needs to stand
    /// alone: "Oil palm unpaid sale — Rp4.3M".
    let title: String
    /// The dense form for a ruled row, where the amount can recede: "Oil palm unpaid".
    let rowTitle: String
    /// The substring of `title` that carries money at risk, tinted as a signal.
    let highlight: String?
    let context: String
    /// Present when the owner can resolve the item by recording a payment.
    let payment: PaymentFollowUp?

    var isUrgent: Bool { severity == .urgent }
}

/// The evidence a "Mark paid" follow-up would capture. Recording a payment still
/// travels the normal capture → propose → confirm path; nothing is written directly.
struct PaymentFollowUp: Equatable {
    let cropID: UUID
    let cropName: String
    let amount: Int
    let saleDate: Date?

    var suggestedText: String {
        "Payment received for the \(cropName.lowercased()) sale of "
            + SekebunFormatters.moneyExact(amount) + "."
    }
}

enum AttentionPresentation {

    /// Ordered actions for a farm. Multiple receivables collapse into one money line
    /// so the owner reads a single number rather than counting sales.
    static func actions(
        items: [AttentionItem],
        activities: [Activity],
        asOf: Date
    ) -> [AttentionAction] {
        let receivables = items.filter { $0.reason == .receivable }
        var output: [AttentionAction] = []

        if receivables.count > 1 {
            let total = receivables
                .compactMap { unpaidActivity(for: $0, in: activities)?.totalValue }
                .reduce(0, +)
            let names = receivables.map(\.cropName).joined(separator: " and ")
            let amount = SekebunFormatters.money(total)
            output.append(
                AttentionAction(
                    id: "grouped-receivables",
                    cropID: receivables.first?.cropID,
                    cropName: names,
                    severity: .urgent,
                    symbolName: "banknote",
                    title: "\(receivables.count) unpaid sales — \(amount) outstanding",
                    rowTitle: "\(receivables.count) unpaid sales",
                    highlight: amount,
                    context: "\(names) · \(amount) outstanding",
                    payment: nil
                )
            )
        } else if let receivable = receivables.first {
            output.append(action(for: receivable, activities: activities, asOf: asOf))
        }

        output.append(
            contentsOf: items
                .filter { $0.reason != .receivable }
                .map { action(for: $0, activities: activities, asOf: asOf) }
        )
        return output
    }

    /// The single next step for one crop, used by the Farm card.
    static func next(for cropID: UUID, in actions: [AttentionAction]) -> AttentionAction? {
        actions.first { $0.cropID == cropID }
    }

    // MARK: - Individual items

    private static func action(
        for item: AttentionItem,
        activities: [Activity],
        asOf: Date
    ) -> AttentionAction {
        let crop = item.cropName
        let evidenceDay = item.evidenceDate.map { SekebunFormatters.day($0, relativeTo: asOf) }

        switch item.reason {
        case .receivable:
            let activity = unpaidActivity(for: item, in: activities)
            let total = activity?.totalValue ?? 0
            let amount = SekebunFormatters.money(total)
            let sender = activity?.evidence?.sender
            return AttentionAction(
                id: item.id,
                cropID: item.cropID,
                cropName: crop,
                severity: item.severity,
                symbolName: "banknote",
                title: "\(crop) unpaid sale — \(amount)",
                rowTitle: "\(crop) unpaid",
                highlight: amount,
                context: [crop, sender, evidenceDay].compactMap { $0 }.joined(separator: " · "),
                payment: PaymentFollowUp(
                    cropID: item.cropID,
                    cropName: crop,
                    amount: total,
                    saleDate: activity?.date
                )
            )

        case .fertilizerDue:
            return AttentionAction(
                id: item.id,
                cropID: item.cropID,
                cropName: crop,
                severity: item.severity,
                symbolName: "drop",
                title: "Fertilizer round due — \(crop.lowercased())",
                rowTitle: "Fertilizer round due",
                highlight: nil,
                context: [crop, "60 ha", evidenceDay.map { "noted \($0)" }]
                    .compactMap { $0 }.joined(separator: " · "),
                payment: nil
            )

        case .pruningDue:
            return AttentionAction(
                id: item.id,
                cropID: item.cropID,
                cropName: crop,
                severity: item.severity,
                symbolName: "scissors",
                title: "Pruning due — \(crop.lowercased())",
                rowTitle: "Pruning due",
                highlight: nil,
                context: [crop, "before fruit set", evidenceDay.map { "noted \($0)" }]
                    .compactMap { $0 }.joined(separator: " · "),
                payment: nil
            )

        case .staleEvidence:
            let age = SekebunFormatters.freshness(from: item.evidenceDate, relativeTo: asOf)
            let hasEvidence = item.evidenceDate != nil
            return AttentionAction(
                id: item.id,
                cropID: item.cropID,
                cropName: crop,
                severity: item.severity,
                symbolName: "clock",
                title: hasEvidence
                    ? "Check \(crop.lowercased()) evidence — \(age) old"
                    : "No \(crop.lowercased()) evidence yet",
                rowTitle: hasEvidence ? "Evidence \(age) old" : "No evidence yet",
                highlight: nil,
                context: [crop, evidenceDay.map { "since \($0)" } ?? "nothing recorded"]
                    .joined(separator: " · "),
                payment: nil
            )

        case .lowConfidence:
            return AttentionAction(
                id: item.id,
                cropID: item.cropID,
                cropName: crop,
                severity: item.severity,
                symbolName: "questionmark.circle",
                title: "Confirm \(crop.lowercased()) field report",
                rowTitle: "Confirm field report",
                highlight: nil,
                context: [crop, "low confidence", evidenceDay]
                    .compactMap { $0 }.joined(separator: " · "),
                payment: nil
            )

        // Goal-aware items already carry their own sentence and reason from the
        // rule that produced them: the rule knows the numbers, so it writes the
        // line rather than having it reconstructed here from a reason code.
        case .programPace, .rotationGap, .treatmentFollowUp,
             .costAnomaly, .observationSpike, .baselineMissing, .stageTransition:
            return AttentionAction(
                id: item.id,
                cropID: item.cropID,
                cropName: crop,
                severity: item.severity,
                symbolName: item.reason.symbolName,
                title: item.title,
                rowTitle: item.title,
                highlight: nil,
                context: [crop, item.detail].joined(separator: " · "),
                payment: nil
            )
        }
    }

    private static func unpaidActivity(for item: AttentionItem, in activities: [Activity]) -> Activity? {
        activities.first { "receivable-\($0.id.uuidString)" == item.id }
    }
}
