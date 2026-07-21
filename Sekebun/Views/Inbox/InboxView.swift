import SwiftData
import SwiftUI

struct InboxView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \ExtractionDraft.createdAt, order: .reverse) private var drafts: [ExtractionDraft]
    @Query(sort: \Crop.name) private var crops: [Crop]
    @State private var stagedConfirmedDraftIDs: Set<UUID> = []

    var body: some View {
        List {
            if pending.isEmpty {
                ContentUnavailableView(
                    "Nothing to review",
                    systemImage: "checkmark.circle",
                    description: Text("New field evidence will wait here for your confirmation.")
                )
            } else {
                Section {
                    ForEach(pending) { draft in
                        if draft.status == .pending {
                            NavigationLink {
                                ReviewProposalView(draft: draft)
                            } label: {
                                DraftRow(draft: draft, cropName: cropName(for: draft), presentsAsPending: true)
                            }
                        } else {
                            DraftRow(draft: draft, cropName: cropName(for: draft), presentsAsPending: true)
                        }
                    }
                } header: {
                    sectionHeader(
                        "Pending review",
                        count: pending.count,
                        identifier: "inbox-pending-review-section"
                    )
                } footer: {
                    Text("Farm records update only after you review the source and confirm.")
                }
            }

            if !confirmed.isEmpty {
                Section {
                    ForEach(confirmed) { draft in
                        DraftRow(draft: draft, cropName: cropName(for: draft), presentsAsPending: false)
                    }
                } header: {
                    sectionHeader(
                        "Confirmed",
                        count: confirmed.count,
                        identifier: "inbox-confirmed-section"
                    )
                } footer: {
                    Text("Confirmed evidence stays attached to its farm record.")
                }
            }
        }
        .navigationTitle("Inbox")
        .listStyle(.insetGrouped)
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: stateSignature)
        .sensoryFeedback(.success, trigger: confirmed.count)
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivitySaved)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            stagedConfirmedDraftIDs.insert(event.draftID)
        }
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivityConfirmed)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            if reduceMotion {
                stagedConfirmedDraftIDs.remove(event.draftID)
            } else {
                withAnimation(.smooth(duration: 0.46)) {
                    stagedConfirmedDraftIDs.remove(event.draftID)
                }
            }
        }
    }

    private var pending: [ExtractionDraft] {
        drafts.filter { $0.status == .pending || stagedConfirmedDraftIDs.contains($0.id) }
    }
    private var confirmed: [ExtractionDraft] {
        drafts.filter { $0.status == .confirmed && !stagedConfirmedDraftIDs.contains($0.id) }
    }
    private var stateSignature: String {
        let records = drafts.map { "\($0.id)-\($0.status.rawValue)" }.joined()
        let staged = stagedConfirmedDraftIDs.map(\.uuidString).sorted().joined()
        return records + staged
    }

    private func cropName(for draft: ExtractionDraft) -> String {
        guard let cropID = draft.proposedCropID else { return "Farm-wide" }
        return crops.first(where: { $0.id == cropID })?.name ?? "Unknown crop"
    }

    private func sectionHeader(_ title: String, count: Int, identifier: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
            Spacer()
            Text(count, format: .number)
                .font(.caption2.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityLabel("\(count) items")
        }
        .accessibilityIdentifier(identifier)
    }
}

private struct DraftRow: View {
    let draft: ExtractionDraft
    let cropName: String
    let presentsAsPending: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            evidenceGlyph

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let primaryMetric {
                        Text(primaryMetric)
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                HStack(spacing: 6) {
                    outcomeChip

                    Text(contextLine)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    statusChip
                }
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityIdentifier(
            draft.status == .pending
                ? "inbox-pending-draft-\(draft.id.uuidString.lowercased())"
                : "inbox-confirmed-draft-\(draft.id.uuidString.lowercased())"
        )
    }

    private var evidenceGlyph: some View {
        Image(systemName: evidenceSymbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(presentsAsPending ? Color.green : .secondary)
            .frame(width: 30, height: 30)
            .background(
                (presentsAsPending ? Color.green : Color.secondary)
                    .opacity(0.1),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .accessibilityHidden(true)
    }

    private var outcomeChip: some View {
        Label(activityName, systemImage: draft.proposedActivityType?.symbolName ?? "questionmark")
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)
    }

    private var statusChip: some View {
        Text(presentsAsPending ? "Review" : "Confirmed")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(presentsAsPending ? Color.orange : Color.green)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                (presentsAsPending ? Color.orange : Color.green).opacity(0.11),
                in: Capsule()
            )
    }

    private var title: String {
        switch draft.proposedActivityType {
        case .harvest: "Oil palm harvest report"
        case .sell: "Oil palm sale"
        case .fertilize: "Fertilizer application"
        case .buyInput where draft.evidence?.kind == .receipt: "Fertilizer receipt"
        case .buyInput: "Input purchase"
        case .spray: "Crop treatment"
        case .trim: "Field maintenance"
        case .transferMoney: "Money transfer"
        case .observation: "Field observation"
        case nil: draft.failureMessage == nil ? "Field update" : "Manual review needed"
        }
    }

    private var activityName: String {
        draft.proposedActivityType?.displayName ?? "Needs input"
    }

    private var primaryMetric: String? {
        if let total = draft.proposedTotalValue {
            return SekebunFormatters.compactRupiah(total)
        }
        guard let quantity = draft.proposedQuantity else { return nil }
        let value = quantity.formatted(.number.precision(.fractionLength(0...1)))
        return draft.proposedUnit.map { "\(value) \($0)" } ?? value
    }

    private var contextLine: String {
        let source = draft.evidence?.sender ?? evidenceLabel
        return "\(cropName) · \(source) · \(SekebunFormatters.shortDate.string(from: draft.createdAt))"
    }

    private var evidenceSymbol: String {
        switch draft.evidence?.kind {
        case .image, .screenshot: "photo"
        case .receipt: "receipt"
        case .text: "text.quote"
        case nil: "doc"
        }
    }

    private var evidenceLabel: String {
        switch draft.evidence?.kind {
        case .image: "Photo"
        case .screenshot: "Screenshot"
        case .receipt: "Receipt"
        case .text: "Message"
        case nil: "Evidence"
        }
    }

    private var accessibilitySummary: String {
        let metric = primaryMetric.map { ", \($0)" } ?? ""
        let status = presentsAsPending ? "Pending review" : "Confirmed"
        return "\(title)\(metric). \(cropName). \(activityName). \(status). Source from \(draft.evidence?.sender ?? evidenceLabel)."
    }
}
