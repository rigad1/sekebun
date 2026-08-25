import SwiftData
import SwiftUI

/// The Inbox is the farm's input, in two layers.
///
/// Triage comes first and never shares attention: evidence waiting on the owner sits
/// alone at the top. Below it the same evidence, once decided, is filed by kind with
/// running totals — so the screen that receives a receipt is also the screen that can
/// answer what receipts came to this month.
struct InboxView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.sekebunPresentationTiming) private var presentationTiming
    @Query(sort: \ExtractionDraft.createdAt, order: .reverse) private var allDrafts: [ExtractionDraft]
    @Query(sort: \Crop.name) private var allCrops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var allActivities: [Activity]
    @State private var highlightedDraftID: UUID?
    @State private var highlightTask: Task<Void, Never>?
    @AccessibilityFocusState private var focusedDraftID: UUID?

    let activeFarmID: UUID?

    init(activeFarmID: UUID?) {
        self.activeFarmID = activeFarmID
        _allDrafts = Query(
            filter: FarmRouting.inboxDraftPredicate(activeFarmID: activeFarmID),
            sort: \ExtractionDraft.createdAt,
            order: .reverse
        )
        _allCrops = Query(
            filter: FarmRouting.cropPredicate(activeFarmID: activeFarmID),
            sort: \Crop.name
        )
        _allActivities = Query(
            filter: FarmRouting.activityPredicate(activeFarmID: activeFarmID),
            sort: \Activity.date,
            order: .reverse
        )
    }

    private var drafts: [ExtractionDraft] {
        FarmRouting.inboxDrafts(activeFarmID: activeFarmID, from: allDrafts, crops: allCrops)
    }
    private var crops: [Crop] {
        FarmRouting.crops(activeFarmID: activeFarmID, from: allCrops)
    }
    private var activities: [Activity] {
        FarmRouting.activities(activeFarmID: activeFarmID, from: allActivities, crops: allCrops)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                decisionSection
                    .sekebunEntrance(0)
                    .sekebunScrollDepth()
                if !duplicates.isEmpty {
                    duplicateSection
                        .sekebunEntrance(1)
                        .sekebunScrollDepth()
                }
                ledgerSection
                    .sekebunEntrance(2)
                    .sekebunScrollDepth()
                recentSection
                    .sekebunEntrance(3)
                    .sekebunScrollDepth()
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.top, 4)
            .padding(.bottom, ShellChromeMetrics.barLift(isCompact: false) + 24)
        }
        .sekebunChromeScroll()
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Inbox")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivityConfirmed)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            Task { @MainActor in
                await Task.yield()
                presentConfirmationIfVisible(event)
            }
        }
        .onChange(of: activeFarmID) { clearTransientPresentation() }
        .onChange(of: visibleDraftIDs) {
            guard let highlightedDraftID, visibleConfirmedDraftIDs.contains(highlightedDraftID) else {
                clearTransientPresentation()
                return
            }
        }
        .onDisappear { clearTransientPresentation() }
    }

    // MARK: - Decisions

    @ViewBuilder
    private var decisionSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Needs your decision", systemImage: "circle.dashed") {
                if !decisionDrafts.isEmpty {
                    SekebunCountBadge(count: decisionDrafts.count)
                }
            }
            .accessibilityIdentifier("inbox-pending-review-section")

            if decisionDrafts.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(SekebunVisualLanguage.accent)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Inbox clear")
                            .font(SekebunTypography.rowTitle)
                        Text("New evidence waits here when it needs your confirmation")
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(11)
                .sekebunGlassCard()
            } else {
                VStack(spacing: 6) {
                    ForEach(decisionDrafts) { draft in
                        NavigationLink {
                            ReviewProposalView(activeFarmID: activeFarmID, draft: draft)
                        } label: {
                            DecisionCard(draft: draft, cropName: cropName(for: draft))
                        }
                        .buttonStyle(SekebunPressStyle())
                    }
                }

                Text("Records update only after you confirm.")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var duplicateSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Possible duplicate", systemImage: "doc.on.doc") {
                SekebunCountBadge(count: duplicates.count, tint: .secondary)
            }
            .accessibilityIdentifier("inbox-duplicate-section")

            VStack(spacing: 6) {
                ForEach(duplicates) { draft in
                    NavigationLink {
                        ReviewProposalView(activeFarmID: activeFarmID, draft: draft)
                    } label: {
                        DecisionCard(draft: draft, cropName: cropName(for: draft))
                    }
                    .buttonStyle(SekebunPressStyle())
                }
            }
        }
    }

    // MARK: - Ledger folders

    private var ledgerSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SekebunSectionLabel("Ledger") {
                Text(SekebunFormatters.monthName.string(from: summaryMonth))
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(SekebunVisualLanguage.accent)
            }

            // An explicit two-up layout rather than a LazyVGrid: a lazy grid nested in
            // a lazy stack measures its width late and collapses to one column.
            VStack(spacing: 8) {
                ForEach(folderRows, id: \.first?.id) { row in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(row) { summary in
                            folderLink(summary)
                        }
                        if row.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
        }
    }

    private func folderLink(_ summary: LedgerFolderSummary) -> some View {
        NavigationLink {
            LedgerFolderView(folder: summary.folder, activeFarmID: activeFarmID)
        } label: {
            FolderTile(summary: summary)
        }
        .buttonStyle(SekebunPressStyle())
        .accessibilityIdentifier("ledger-folder-\(summary.folder.rawValue)")
    }

    /// Two per row at standard sizes, one per row once type grows past the point
    /// where a rollup and its title can share a line.
    private var folderRows: [[LedgerFolderSummary]] {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return stride(from: 0, to: folderSummaries.count, by: perRow).map { start in
            Array(folderSummaries[start..<min(start + perRow, folderSummaries.count)])
        }
    }

    // MARK: - Recent

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // No count here: the folders above hold the full history, and a total
            // beside a six-row tail reads as a promise the section does not keep.
            SekebunSectionLabel("Recently resolved")
                .accessibilityIdentifier("inbox-confirmed-section")

            VStack(spacing: 0) {
                ForEach(Array(recentResolved.enumerated()), id: \.element.id) { index, draft in
                    if index > 0 { SekebunRule(leadingInset: 32) }
                    resolvedRow(draft)
                }
                if recentResolved.isEmpty {
                    Text("Confirmed and filed evidence appears here.")
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            }
            .padding(.horizontal, 12)
            .sekebunCard()
        }
    }

    @ViewBuilder
    private func resolvedRow(_ draft: ExtractionDraft) -> some View {
        let row = SekebunLedgerRow(
            systemImage: draft.proposedActivityType?.symbolName ?? "doc",
            title: EvidenceReviewPresentation.inboxTitle(
                for: draft.proposedActivityType,
                cropName: cropName(for: draft),
                evidenceKind: draft.evidence?.kind,
                failureMessage: draft.failureMessage
            ),
            subtitle: draft.evidence?.sender ?? evidenceLabel(for: draft),
            amount: compactMetric(for: draft),
            provenance: SekebunFormatters.day(draft.createdAt, relativeTo: DemoClock.asOf),
            tint: cropTint(for: draft)
        )
        .background(
            SekebunVisualLanguage.accentWash.opacity(highlightedDraftID == draft.id ? 1 : 0),
            in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner, style: .continuous)
        )
        .animation(
            prefersStaticPresentation
                ? nil
                : SekebunMotionPolicy(reduceMotion: false).animation(for: .success),
            value: highlightedDraftID
        )
        .accessibilityIdentifier(
            draft.status == .pending
                ? "inbox-pending-draft-\(draft.id.uuidString.lowercased())"
                : "inbox-confirmed-draft-\(draft.id.uuidString.lowercased())"
        )

        if draft.status == .confirmed {
            row.accessibilityFocused($focusedDraftID, equals: draft.id)
        } else {
            NavigationLink {
                ReviewProposalView(activeFarmID: activeFarmID, draft: draft)
            } label: { row }
                .buttonStyle(SekebunPressStyle())
        }
    }

    // MARK: - Data

    private var confirmed: [ExtractionDraft] {
        drafts.filter { InboxPresentationPolicy.section(for: $0.status) == .confirmed }
    }
    private var decisionDrafts: [ExtractionDraft] {
        drafts.filter { InboxPresentationPolicy.presentationGroup(for: $0.status) == .decision }
    }
    private var duplicates: [ExtractionDraft] {
        drafts.filter { InboxPresentationPolicy.presentationGroup(for: $0.status) == .exception }
    }
    private var resolvedDrafts: [ExtractionDraft] {
        drafts.filter { InboxPresentationPolicy.presentationGroup(for: $0.status) == .resolved }
    }
    /// The full resolved history lives in the folders; this is only the tail.
    private var recentResolved: [ExtractionDraft] { Array(resolvedDrafts.prefix(6)) }
    private var filedDrafts: [ExtractionDraft] {
        drafts.filter { $0.status == .filed || $0.status == .duplicate }
    }
    private var visibleDraftIDs: Set<UUID> { Set(drafts.map(\.id)) }
    private var visibleConfirmedDraftIDs: Set<UUID> { Set(confirmed.map(\.id)) }
    private var prefersStaticPresentation: Bool {
        reduceMotion || dynamicTypeSize.isAccessibilitySize
    }

    private var summaryMonth: Date {
        LedgerFolderPresentation.summaryMonth(
            activities: activities,
            asOf: DemoClock.asOf,
            calendar: FarmAnalytics.localCalendar
        )
    }

    private var folderSummaries: [LedgerFolderSummary] {
        LedgerFolderPresentation.summaries(
            activities: activities,
            filedDrafts: filedDrafts,
            month: summaryMonth,
            calendar: FarmAnalytics.localCalendar
        )
    }

    private func cropName(for draft: ExtractionDraft) -> String {
        guard let cropID = draft.proposedCropID else { return "Farm-wide" }
        return crops.first(where: { $0.id == cropID })?.name ?? "Unknown crop"
    }

    private func cropTint(for draft: ExtractionDraft) -> Color {
        guard let cropID = draft.proposedCropID,
              let crop = crops.first(where: { $0.id == cropID })
        else { return .secondary }
        return crop.type.accentColor
    }

    private func evidenceLabel(for draft: ExtractionDraft) -> String {
        switch draft.evidence?.kind {
        case .image: "Photo"
        case .screenshot: "Screenshot"
        case .receipt: "Receipt"
        case .text: "Message"
        case nil: "Evidence"
        }
    }

    /// The row-sized metric. The full equation stays in Review, where the owner is
    /// checking the arithmetic rather than scanning.
    private func compactMetric(for draft: ExtractionDraft) -> String? {
        if let total = draft.proposedTotalValue {
            return SekebunFormatters.money(total)
        }
        guard let quantity = draft.proposedQuantity else { return nil }
        if draft.proposedUnit?.lowercased() == "kg" {
            return SekebunFormatters.weight(kilograms: quantity)
        }
        let value = quantity.formatted(.number.precision(.fractionLength(0...1)))
        return draft.proposedUnit.map { value + " " + $0 } ?? value
    }

    // MARK: - Confirmation presentation

    private func presentConfirmationIfVisible(_ event: ConfirmationCascadeEvent) {
        guard let draftID = InboxPresentationPolicy.targetDraftID(
            for: event,
            activeFarmID: activeFarmID,
            visibleConfirmedDraftIDs: visibleConfirmedDraftIDs
        ) else { return }

        clearTransientPresentation()
        highlightedDraftID = draftID
        if prefersStaticPresentation {
            focusedDraftID = draftID
        }

        let initiatingFarmID = event.farmID
        highlightTask = Task { @MainActor in
            if !prefersStaticPresentation {
                try? await Task.sleep(for: presentationTiming.inboxFocusDelay)
                guard
                    !Task.isCancelled,
                    FarmScopedPresentationPolicy.mayPresent(
                        initiatingFarmID: initiatingFarmID,
                        activeFarmID: activeFarmID
                    ),
                    visibleConfirmedDraftIDs.contains(draftID),
                    highlightedDraftID == draftID
                else { return }
                focusedDraftID = draftID
            }

            try? await Task.sleep(for: presentationTiming.inboxHighlightVisibleDuration)
            guard
                !Task.isCancelled,
                FarmScopedPresentationPolicy.mayPresent(
                    initiatingFarmID: initiatingFarmID,
                    activeFarmID: activeFarmID
                ),
                highlightedDraftID == draftID
            else { return }
            highlightedDraftID = nil
            focusedDraftID = nil
            highlightTask = nil
        }
    }

    private func clearTransientPresentation() {
        highlightTask?.cancel()
        highlightTask = nil
        highlightedDraftID = nil
        focusedDraftID = nil
    }
}

// MARK: - Decision card

/// Evidence waiting on the owner. It leads with the source, because the first
/// question in review is always "what am I looking at?".
private struct DecisionCard: View {
    let draft: ExtractionDraft
    let cropName: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            SekebunGlyphWell(
                systemImage: evidenceSymbol,
                tint: statusTint,
                wash: statusTint.opacity(0.12),
                size: 30
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(SekebunTypography.rowTitle)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let metric {
                    Text(metric)
                        .font(SekebunTypography.data.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .accessibilityIdentifier("inbox-primary-metric-\(draft.id.uuidString.lowercased())")
                }

                Text(context)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            // A Spacer here would absorb the row's slack and squeeze the text into
            // premature truncation; letting the stack claim the width avoids that.
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: statusSymbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(statusTint)
                .accessibilityHidden(true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sekebunGlassCard()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityIdentifier(
            draft.status == .pending
                ? "inbox-pending-draft-\(draft.id.uuidString.lowercased())"
                : "inbox-attention-draft-\(draft.id.uuidString.lowercased())"
        )
    }

    private var title: String {
        EvidenceReviewPresentation.inboxTitle(
            for: draft.proposedActivityType,
            cropName: cropName,
            evidenceKind: draft.evidence?.kind,
            failureMessage: draft.failureMessage
        )
    }

    private var metric: String? {
        if draft.proposedActivityType == .sell {
            guard let total = draft.proposedTotalValue else { return compactPayment }
            return SekebunFormatters.money(total) + " · " + compactPayment
        }
        if let total = draft.proposedTotalValue { return SekebunFormatters.money(total) }
        guard let quantity = draft.proposedQuantity else { return nil }
        if draft.proposedUnit?.lowercased() == "kg" {
            return SekebunFormatters.weight(kilograms: quantity)
        }
        let value = quantity.formatted(.number.precision(.fractionLength(0...1)))
        return draft.proposedUnit.map { value + " " + $0 } ?? value
    }

    /// Review states payment in full; a card only has room for the state itself.
    private var compactPayment: String {
        switch draft.proposedPaymentState {
        case .paid: "Paid"
        case .partiallyPaid: "Part paid"
        case .unpaid: "Unpaid"
        case nil: "Payment unrecorded"
        }
    }

    private var context: String {
        let destination = draft.proposedFarmID == nil ? "Unassigned" : cropName
        let source = draft.evidence?.sender ?? evidenceLabel
        return [destination, source, SekebunFormatters.day(draft.createdAt)]
            .joined(separator: " · ")
    }

    /// Pending, failed, and duplicate are distinguished by symbol rather than colour;
    /// only genuine urgency earns the signal hue.
    private var statusTint: Color {
        draft.status == .failed ? SekebunVisualLanguage.signal : .secondary
    }

    private var statusSymbol: String {
        switch draft.status {
        case .pending: "circle.dashed"
        case .failed: "exclamationmark.triangle.fill"
        case .duplicate: "doc.on.doc"
        case .confirmed: "checkmark.seal.fill"
        case .filed: "archivebox.fill"
        case .discarded: "xmark.circle"
        }
    }

    private var evidenceSymbol: String {
        if draft.status == .failed { return "exclamationmark.triangle" }
        if draft.status == .duplicate { return "doc.on.doc" }
        return switch draft.evidence?.kind {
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

    private var statusTitle: String {
        switch draft.status {
        case .pending: "Needs decision"
        case .confirmed: "Recorded"
        case .failed: "Couldn't read"
        case .duplicate: "Duplicate"
        case .filed: "Filed"
        case .discarded: "Discarded"
        }
    }

    private var accessibilitySummary: String {
        [title, metric, context, statusTitle].compactMap { $0 }.joined(separator: ". ") + "."
    }
}

// MARK: - Folder tile

private struct FolderTile: View {
    let summary: LedgerFolderSummary

    var body: some View {
        HStack(spacing: 10) {
            SekebunGlyphWell(
                systemImage: summary.folder.symbolName,
                tint: summary.isEmpty ? .secondary : SekebunVisualLanguage.accent,
                wash: summary.isEmpty
                    ? Color.primary.opacity(0.06)
                    : SekebunVisualLanguage.accentWash,
                size: 26
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(summary.folder.title)
                    .font(SekebunTypography.rowTitle)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(summary.detail)
                    .font(SekebunTypography.provenance.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(summary.count, format: .number)
                .font(SekebunTypography.provenance.monospacedDigit())
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .sekebunCard()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(summary.folder.title), \(summary.count) items, \(summary.detail)")
    }
}
