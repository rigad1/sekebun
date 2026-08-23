import SwiftData
import SwiftUI

/// One folder of the ledger, grouped by month with a running total per month.
///
/// This is the answer to "what did inputs cost this month?" — the question the flat
/// chronological inbox could never answer.
struct LedgerFolderView: View {
    @Query(sort: \Activity.date, order: .reverse) private var allActivities: [Activity]
    @Query(sort: \Crop.name) private var allCrops: [Crop]
    @Query(sort: \ExtractionDraft.createdAt, order: .reverse) private var allDrafts: [ExtractionDraft]
    @State private var selectedActivity: Activity?

    let folder: LedgerFolder
    let activeFarmID: UUID?

    init(folder: LedgerFolder, activeFarmID: UUID?) {
        self.folder = folder
        self.activeFarmID = activeFarmID
        _allActivities = Query(
            filter: FarmRouting.activityPredicate(activeFarmID: activeFarmID),
            sort: \Activity.date,
            order: .reverse
        )
        _allCrops = Query(
            filter: FarmRouting.cropPredicate(activeFarmID: activeFarmID),
            sort: \Crop.name
        )
        _allDrafts = Query(
            filter: FarmRouting.inboxDraftPredicate(activeFarmID: activeFarmID),
            sort: \ExtractionDraft.createdAt,
            order: .reverse
        )
    }

    private var crops: [Crop] { FarmRouting.crops(activeFarmID: activeFarmID, from: allCrops) }
    private var activities: [Activity] {
        LedgerFolderPresentation.activities(
            in: folder,
            from: FarmRouting.activities(activeFarmID: activeFarmID, from: allActivities, crops: allCrops)
        )
    }
    private var filedDrafts: [ExtractionDraft] {
        FarmRouting.inboxDrafts(activeFarmID: activeFarmID, from: allDrafts, crops: allCrops)
            .filter { $0.status == .filed || $0.status == .duplicate }
    }

    private var months: [(month: Date, records: [Activity])] {
        let calendar = FarmAnalytics.localCalendar
        let grouped = Dictionary(grouping: activities) { activity in
            calendar.date(from: calendar.dateComponents([.year, .month], from: activity.date)) ?? activity.date
        }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0, default: []].sorted { $0.date > $1.date }) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                if folder == .filed {
                    filedList
                } else if months.isEmpty {
                    emptyState
                } else {
                    ForEach(months, id: \.month) { group in
                        monthSection(month: group.month, records: group.records)
                    }
                }
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.top, 4)
            .padding(.bottom, 36)
        }
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle(folder.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedActivity) { activity in
            LedgerRecordSheet(activity: activity, cropName: cropName(for: activity))
        }
    }

    private func monthSection(month: Date, records: [Activity]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel(monthTitle(month)) {
                Text(total(for: records))
                    .font(SekebunTypography.provenance.monospacedDigit())
                    .foregroundStyle(SekebunVisualLanguage.accent)
            }

            VStack(spacing: 0) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, activity in
                    if index > 0 { SekebunRule(leadingInset: 32) }
                    Button { selectedActivity = activity } label: {
                        SekebunLedgerRow(
                            systemImage: activity.activityType.symbolName,
                            title: rowTitle(for: activity),
                            subtitle: SekebunText.withoutFixtureTag(activity.notes)
                                ?? activity.evidence?.sender,
                            amount: amount(for: activity),
                            provenance: SekebunFormatters.day(activity.date, relativeTo: DemoClock.asOf),
                            tint: cropTint(for: activity),
                            amountIsSignal: isUnpaid(activity)
                        )
                    }
                    .buttonStyle(SekebunPressStyle())
                }
            }
            .padding(.horizontal, 12)
            .sekebunCard()
        }
    }

    private var filedList: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Kept as evidence") {
                SekebunCountBadge(count: filedDrafts.count, tint: .secondary)
            }
            if filedDrafts.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(filedDrafts.enumerated()), id: \.element.id) { index, draft in
                        if index > 0 { SekebunRule(leadingInset: 32) }
                        NavigationLink {
                            ReviewProposalView(activeFarmID: activeFarmID, draft: draft)
                        } label: {
                            SekebunLedgerRow(
                                systemImage: draft.status == .duplicate ? "doc.on.doc" : "archivebox",
                                title: EvidenceReviewPresentation.inboxTitle(
                                    for: draft.proposedActivityType,
                                    cropName: draft.proposedCropID
                                        .flatMap { id in crops.first(where: { $0.id == id })?.name }
                                        ?? "Farm-wide",
                                    evidenceKind: draft.evidence?.kind,
                                    failureMessage: draft.failureMessage
                                ),
                                subtitle: draft.status == .duplicate ? "Duplicate evidence" : "No record created",
                                provenance: SekebunFormatters.day(draft.createdAt, relativeTo: DemoClock.asOf),
                                showsChevron: true
                            )
                        }
                        .buttonStyle(SekebunPressStyle())
                    }
                }
                .padding(.horizontal, 12)
                .sekebunCard()
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Nothing here yet")
                .font(SekebunTypography.rowTitle)
            Text("Confirmed \(folder.title.lowercased()) will be filed here.")
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .sekebunCard()
    }

    // MARK: - Presentation

    private func monthTitle(_ month: Date) -> String {
        let calendar = FarmAnalytics.localCalendar
        let sameYear = calendar.component(.year, from: month)
            == calendar.component(.year, from: DemoClock.asOf)
        return sameYear
            ? SekebunFormatters.monthName.string(from: month)
            : month.formatted(.dateTime.month(.wide).year())
    }

    private func total(for records: [Activity]) -> String {
        switch folder.measure {
        case .money:
            return SekebunFormatters.money(records.reduce(0) { $0 + ($1.totalValue ?? 0) })
        case .weight:
            let kilograms = records.reduce(0.0) { partial, activity in
                guard activity.unit?.lowercased() == "kg" else { return partial }
                return partial + (activity.quantity ?? 0)
            }
            return SekebunFormatters.weight(kilograms: kilograms)
        case .countOnly:
            return "\(records.count)"
        }
    }

    private func rowTitle(for activity: Activity) -> String {
        guard let cropID = activity.cropID,
              let crop = crops.first(where: { $0.id == cropID })
        else { return activity.activityType.displayName }
        return crop.type.shortName + " " + activity.activityType.displayName.lowercased()
    }

    private func amount(for activity: Activity) -> String? {
        switch folder.measure {
        case .money:
            return activity.totalValue.map(SekebunFormatters.money)
        case .weight:
            guard let quantity = activity.quantity else { return nil }
            return activity.unit?.lowercased() == "kg"
                ? SekebunFormatters.weight(kilograms: quantity)
                : quantity.formatted(.number.precision(.fractionLength(0...1)))
        case .countOnly:
            return nil
        }
    }

    private func isUnpaid(_ activity: Activity) -> Bool {
        activity.activityType == .sell && (activity.paymentState ?? .unpaid) != .paid
    }

    private func cropTint(for activity: Activity) -> Color {
        guard let cropID = activity.cropID,
              let crop = crops.first(where: { $0.id == cropID })
        else { return .secondary }
        return crop.type.accentColor
    }

    private func cropName(for activity: Activity) -> String {
        guard let cropID = activity.cropID,
              let crop = crops.first(where: { $0.id == cropID })
        else { return "Farm-wide" }
        return crop.name
    }
}

// MARK: - Record sheet

/// A confirmed record and the evidence behind it. Source text is shown verbatim.
struct LedgerRecordSheet: View {
    @Environment(\.dismiss) private var dismiss
    let activity: Activity
    let cropName: String

    var body: some View {
        NavigationStack {
            List {
                Section("Record") {
                    LabeledContent("Kind", value: activity.activityType.displayName)
                    LabeledContent("Crop", value: cropName)
                    LabeledContent("Date", value: SekebunFormatters.fullDate.string(from: activity.date))
                    if let quantity = activity.quantity, let unit = activity.unit {
                        LabeledContent(
                            "Quantity",
                            value: "\(quantity.formatted(.number.precision(.fractionLength(0...1)))) \(unit)"
                        )
                        .monospacedDigit()
                    }
                    if let total = activity.totalValue {
                        LabeledContent("Value", value: SekebunFormatters.moneyExact(total))
                            .monospacedDigit()
                    }
                    if activity.activityType == .sell {
                        LabeledContent(
                            "Payment",
                            value: EvidenceReviewPresentation.paymentLabel(for: activity.paymentState)
                        )
                    }
                }

                Section("Verification") {
                    HStack {
                        Text("Outcome")
                        Spacer()
                        Label("Confirmed", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(SekebunVisualLanguage.accent)
                    }
                    .accessibilityElement(children: .combine)
                    LabeledContent("Confidence", value: activity.confidence.rawValue.capitalized)
                    LabeledContent(
                        "Source",
                        value: activity.evidence?.channel == .shareExtension ? "Share extension" : "Sekebun"
                    )
                }

                if let evidence = activity.evidence {
                    Section("Source evidence") {
                        if let rawText = evidence.rawText, !rawText.isEmpty {
                            Text(verbatim: rawText)
                                .font(SekebunTypography.body)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let imageData = evidence.imageData, let image = UIImage(data: imageData) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .clipShape(
                                    RoundedRectangle(
                                        cornerRadius: SekebunVisualLanguage.elementCorner,
                                        style: .continuous
                                    )
                                )
                                .accessibilityLabel("Original source image")
                        }
                        Label("Original evidence, unchanged", systemImage: "lock.fill")
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
