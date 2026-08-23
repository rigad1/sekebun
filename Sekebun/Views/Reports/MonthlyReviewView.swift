import SwiftData
import SwiftUI

/// A read-only, on-demand monthly operating review. It projects confirmed
/// records for the selected active farm and never creates a second copy of them.
struct MonthlyReviewView: View {
    @Query(sort: \Farm.createdAt) private var allFarms: [Farm]
    @Query(sort: \Crop.createdAt) private var allCrops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var allActivities: [Activity]

    let activeFarmID: UUID?
    @State private var selectedMonth: Date
    @State private var selectedActivity: Activity?

    init(activeFarmID: UUID?) {
        self.activeFarmID = activeFarmID
        let calendar = FarmAnalytics.localCalendar
        let monthStart = calendar.date(
            from: calendar.dateComponents([.year, .month], from: DemoClock.asOf)
        ) ?? DemoClock.asOf
        _selectedMonth = State(initialValue: monthStart)
        _allFarms = Query(
            filter: FarmRouting.farmPredicate(activeFarmID: activeFarmID),
            sort: \Farm.createdAt
        )
        _allCrops = Query(
            filter: FarmRouting.cropPredicate(activeFarmID: activeFarmID),
            sort: \Crop.createdAt
        )
        _allActivities = Query(
            filter: FarmRouting.activityPredicate(activeFarmID: activeFarmID),
            sort: \Activity.date,
            order: .reverse
        )
    }

    private var farm: Farm? { FarmRouting.farm(activeFarmID: activeFarmID, from: allFarms) }
    private var crops: [Crop] { FarmRouting.crops(activeFarmID: activeFarmID, from: allCrops) }
    private var activities: [Activity] {
        FarmRouting.activities(activeFarmID: activeFarmID, from: allActivities, crops: allCrops)
    }
    private var calendar: Calendar { FarmAnalytics.localCalendar }
    private var review: MonthlyFarmReview {
        FarmAnalytics.monthlyReview(
            farmID: activeFarmID ?? UUID(),
            activities: activities,
            crops: crops,
            month: selectedMonth,
            generatedAt: DemoClock.asOf,
            calendar: calendar
        )
    }
    private var reviewAsOf: Date {
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: review.month) ?? review.month
        return min(DemoClock.asOf, monthEnd.addingTimeInterval(-1))
    }
    private var attention: [AttentionItem] {
        RulesEngine.needsAttention(activities: activities, crops: crops, asOf: reviewAsOf)
    }
    private var monthActivities: [Activity] {
        activities.filter {
            $0.date <= reviewAsOf &&
                calendar.isDate($0.date, equalTo: review.month, toGranularity: .month)
        }
    }
    private var availableMonths: [Date] {
        (0..<12).compactMap { offset in
            calendar.date(byAdding: .month, value: -offset, to: calendar.date(from: calendar.dateComponents([.year, .month], from: DemoClock.asOf))!)
        }
    }

    var body: some View {
        Group {
            if let farm {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        header(farm)
                        summaryGrid
                        cropsSection
                        activitySection
                        attentionSection
                        sourceSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                }
            } else {
                ContentUnavailableView(
                    "Select a farm",
                    systemImage: "square.stack.3d.up.slash",
                    description: Text("Choose the active farm before opening a monthly review.")
                )
            }
        }
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Monthly review")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedActivity) { activity in
            MonthlyReviewRecordSheet(activity: activity)
                .presentationDetents([.medium, .large])
        }
    }

    private func header(_ farm: Farm) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selectedMonth.formatted(.dateTime.month(.wide).year()))
                        .font(SekebunTypography.screenTitle)
                    Text(farm.name)
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    Picker("Month", selection: $selectedMonth) {
                        ForEach(availableMonths, id: \.self) { month in
                            Text(month.formatted(.dateTime.month(.wide).year())).tag(month)
                        }
                    }
                } label: {
                    Label("Change month", systemImage: "calendar")
                        .font(SekebunTypography.provenance.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(SekebunVisualLanguage.surface, in: Capsule())
                }
            }

            Label(
                "Reviewed through \(SekebunFormatters.shortDate.string(from: reviewAsOf)) · \(review.confirmedRecordCount) confirmed records · \(review.evidenceSourceCount) evidence sources",
                systemImage: "checkmark.seal"
            )
            .font(SekebunTypography.provenance)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Month at a glance")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ReviewMetric(label: "Revenue", value: SekebunFormatters.money(review.revenue), tint: .primary)
                ReviewMetric(label: "Costs", value: SekebunFormatters.money(review.costs), tint: .primary)
                ReviewMetric(label: "Net", value: SekebunFormatters.money(review.net), tint: review.net >= 0 ? .primary : SekebunVisualLanguage.signal)
                ReviewMetric(label: "Harvest", value: harvestValue, tint: .primary)
            }
        }
    }

    private var cropsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("By crop")
            VStack(spacing: 0) {
                ForEach(review.crops) { crop in
                    HStack(spacing: 10) {
                        Image(systemName: crop.cropType.symbolName)
                            .foregroundStyle(crop.cropType.accentColor)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(crop.cropName).font(SekebunTypography.rowTitle)
                            Text("\(crop.confirmedRecordCount) confirmed records · \(harvestValue(for: crop)) harvested")
                                .font(SekebunTypography.provenance)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(SekebunFormatters.money(crop.net))
                            .font(SekebunTypography.rowTitle.monospacedDigit())
                    }
                    .padding(.vertical, 11)
                    if crop.id != review.crops.last?.id { Divider().padding(.leading, 34) }
                }
            }
            .padding(.horizontal, 12)
            .sekebunCard()
        }
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Work recorded")
            if review.activityCounts.isEmpty {
                Text("No confirmed activity was recorded this month.")
                    .font(SekebunTypography.body)
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sekebunCard()
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                    alignment: .leading,
                    spacing: 10
                ) {
                    ForEach(review.activityCounts) { item in
                        Label("\(item.count) \(item.activityType.displayName.lowercased())", systemImage: item.activityType.symbolName)
                            .font(SekebunTypography.provenance.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .sekebunCard()
            }
        }
    }

    private var attentionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("What to watch")
            if review.unpaidReceivables > 0 {
                Label(
                    "\(SekebunFormatters.money(review.unpaidReceivables)) remains unpaid",
                    systemImage: "banknote"
                )
                .font(SekebunTypography.provenance.weight(.semibold))
                .foregroundStyle(SekebunVisualLanguage.signal)
            }
            if attention.isEmpty {
                Label("No open attention items at this period.", systemImage: "checkmark.circle.fill")
                    .font(SekebunTypography.body)
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sekebunCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(attention) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: item.severity == .urgent ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(item.severity == .urgent ? SekebunVisualLanguage.signal : .secondary)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(SekebunTypography.rowTitle)
                                Text("\(item.cropName) · \(item.detail)")
                                    .font(SekebunTypography.provenance)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 11)
                        if item.id != attention.last?.id { Divider().padding(.leading, 34) }
                    }
                }
                .padding(.horizontal, 12)
                .sekebunCard()
            }
        }
    }

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Confirmed records")
            if monthActivities.isEmpty {
                Text("No underlying records for this month yet.")
                    .font(SekebunTypography.body)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(monthActivities) { activity in
                        Button { selectedActivity = activity } label: {
                            HStack(spacing: 10) {
                                Image(systemName: activity.activityType.symbolName)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(activity.activityType.displayName).font(SekebunTypography.rowTitle)
                                    Text(activity.notes ?? "Confirmed field update")
                                        .font(SekebunTypography.provenance)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(activity.date.formatted(.dateTime.day().month(.abbreviated)))
                                    .font(SekebunTypography.provenance.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if activity.id != monthActivities.last?.id { Divider().padding(.leading, 34) }
                    }
                }
                .padding(.horizontal, 12)
                .sekebunCard()
            }
        }
    }

    private var harvestValue: String { harvestValue(review.harvestedKilograms) }

    private func harvestValue(_ kilograms: Double) -> String {
        kilograms >= 1_000
            ? "\((kilograms / 1_000).formatted(.number.precision(.fractionLength(0...1)))) t"
            : "\(kilograms.formatted(.number.precision(.fractionLength(0)))) kg"
    }

    private func harvestValue(for crop: MonthlyCropReview) -> String {
        guard crop.harvestedKilograms > 0 else { return "no harvest" }
        return harvestValue(crop.harvestedKilograms)
    }
}

private struct ReviewMetric: View {
    let label: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(SekebunTypography.provenance).foregroundStyle(.secondary)
            Text(value).font(SekebunTypography.rowTitle.monospacedDigit()).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .sekebunCard()
    }
}

private struct MonthlyReviewRecordSheet: View {
    let activity: Activity
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Confirmed record") {
                    LabeledContent("Type", value: activity.activityType.displayName)
                    LabeledContent("Date", value: activity.date.formatted(.dateTime.day().month(.wide).year()))
                    if let quantity = activity.quantity {
                        LabeledContent("Quantity", value: "\(quantity.formatted(.number.precision(.fractionLength(0...1)))) \(activity.unit ?? "")")
                    }
                    if let total = activity.totalValue {
                        LabeledContent("Value", value: SekebunFormatters.rupiah(total))
                    }
                }
                if let notes = activity.notes, !notes.isEmpty {
                    Section("Owner notes") { Text(notes) }
                }
                Section("Source") {
                    LabeledContent("Evidence", value: activity.evidence?.kind.rawValue.capitalized ?? "Attached evidence")
                    if let sender = activity.evidence?.sender { LabeledContent("From", value: sender) }
                    if let evidence = activity.evidence {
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
                                .clipShape(RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner, style: .continuous))
                                .accessibilityLabel("Original source image")
                        }
                        Label("Immutable original evidence", systemImage: "lock.fill")
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
