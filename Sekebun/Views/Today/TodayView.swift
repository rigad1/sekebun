import Charts
import SwiftData
import SwiftUI

/// The owner opens this to orient, notice risk, and decide the next useful action.
struct TodayView: View {
    @Query(sort: \Farm.createdAt) private var farms: [Farm]
    @Query(sort: \Crop.createdAt) private var crops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var activities: [Activity]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedMonth: Date?
    @State private var expandedReceivables = false
    @State private var showsAllAttention = false
    @State private var pulsingCropID: UUID?
    @State private var cascadeAmountToReveal: Int?
    @State private var cascadeCropID: UUID?
    @State private var cascadeActivityID: UUID?
    @State private var cascadeMonth: Date?
    @State private var cascadeTask: Task<Void, Never>?

    private var farm: Farm? { farms.first }
    private var recentActivities: [Activity] { Array(activities.prefix(4)) }
    private var allAttentionItems: [AttentionItem] {
        RulesEngine.needsAttention(activities: activities, crops: crops, asOf: DemoClock.asOf)
    }
    private var attentionActions: [TodayAttentionAction] { makeAttentionActions(from: allAttentionItems) }
    private var visibleAttentionActions: [TodayAttentionAction] { Array(attentionActions.prefix(3)) }
    private var cashflow: [MonthlyCashflowPoint] {
        FarmAnalytics.monthlyCashflow(activities: activities, through: DemoClock.asOf)
    }
    private var orderedCrops: [Crop] {
        crops.sorted { cropOrder($0.type) < cropOrder($1.type) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                if let farm {
                    hero(farm)
                    attentionSection
                    seasonSection
                    cashflowSection
                    recentSection
                } else {
                    ContentUnavailableView(
                        "Farm data is waiting",
                        systemImage: "square.stack.3d.up.slash",
                        description: Text("Add the first field update and Sekebun will shape today around it.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 520)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsAllAttention) {
            AttentionListSheet(actions: attentionActions, crops: crops)
        }
        .sensoryFeedback(.selection, trigger: expandedReceivables)
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivityConfirmed)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            playConfirmationCascade(event)
        }
        .onDisappear {
            cascadeTask?.cancel()
            cascadeTask = nil
        }
    }

    private func hero(_ farm: Farm) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(greeting)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("Today")
                .font(.title.weight(.bold))
                .foregroundStyle(.primary)
            Text(TodayFormatters.heroDate.string(from: DemoClock.asOf))
            Text(farmLine(farm))
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .background(alignment: .topTrailing) {
            if !reduceTransparency {
                RadialGradient(
                    colors: [
                        Color.green.opacity(colorScheme == .dark ? 0.07 : 0.05),
                        Color.green.opacity(0)
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: 116
                )
                .frame(width: 250, height: 130)
                .offset(x: 42, y: -18)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 0..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    private func farmLine(_ farm: Farm) -> String {
        let locality = farm.location.split(separator: ",").first.map(String.init) ?? farm.location
        let duplicateSuffix = " — \(locality)"
        let name = farm.name.hasSuffix(duplicateSuffix)
            ? String(farm.name.dropLast(duplicateSuffix.count))
            : farm.name
        return "\(name) · \(farm.location)"
    }

    private var attentionSection: some View {
        DashboardModule(title: "Needs attention", trailing: attentionActions.isEmpty ? nil : "\(attentionActions.count)") {
            VStack(spacing: 0) {
                if visibleAttentionActions.isEmpty {
                    Label("Everything is up to date", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 12)
                } else {
                    ForEach(Array(visibleAttentionActions.enumerated()), id: \.element.id) { index, action in
                        attentionRow(action)
                        if index < visibleAttentionActions.count - 1 || (action.isGrouped && expandedReceivables) {
                            Divider().padding(.leading, 48)
                        }
                    }
                }
            }
            .background(
                Color(uiColor: .secondarySystemBackground),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )

            if attentionActions.count > visibleAttentionActions.count {
                Button("View all") { showsAllAttention = true }
                    .font(.footnote.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func attentionRow(_ action: TodayAttentionAction) -> some View {
        switch action.kind {
        case .groupedReceivables(let items):
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                    expandedReceivables.toggle()
                }
            } label: {
                AttentionActionLabel(
                    action: action,
                    disclosureExpanded: expandedReceivables
                )
            }
            .buttonStyle(.plain)

            if expandedReceivables {
                ForEach(items) { item in
                    if let crop = crops.first(where: { $0.id == item.cropID }) {
                        NavigationLink {
                            CropDetailView(crop: crop)
                        } label: {
                            ReceivableDetailLabel(
                                item: item,
                                amount: unpaidActivity(for: item)?.totalValue,
                                sender: unpaidActivity(for: item)?.evidence?.sender
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

        case .single(let item):
            if let crop = crops.first(where: { $0.id == item.cropID }) {
                NavigationLink {
                    CropDetailView(crop: crop)
                } label: {
                    AttentionActionLabel(action: action)
                }
                .buttonStyle(.plain)
            } else {
                AttentionActionLabel(action: action)
            }
        }
    }

    private var seasonSection: some View {
        DashboardModule(title: "Seasons", trailing: "Jan–Dec") {
            TodaySeasonStack(crops: orderedCrops, pulsingCropID: pulsingCropID)
                .padding(12)
                .background(
                    Color(uiColor: .secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
        }
    }

    private var cashflowSection: some View {
        let focus = selectedPoint ?? cashflow.last
        let displayedFocus = adjustedCashflowPoint(focus)
        return DashboardModule(title: "Cashflow", trailing: focus.map { TodayFormatters.month.string(from: $0.month) } ?? "12 months") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 0) {
                    CashMetric(label: "Revenue", value: displayedFocus?.revenue ?? 0)
                    Divider().frame(height: 38)
                    CashMetric(label: "Costs", value: displayedFocus?.costs ?? 0)
                    Divider().frame(height: 38)
                    CashMetric(label: "Net", value: displayedFocus?.net ?? 0)
                }

                Chart(cashflow) { point in
                    BarMark(x: .value("Month", point.month, unit: .month), y: .value("Revenue", point.revenue))
                        .foregroundStyle(Color.green.opacity(0.82))
                    BarMark(x: .value("Month", point.month, unit: .month), y: .value("Costs", -point.costs))
                        .foregroundStyle(Color.secondary.opacity(0.48))
                    LineMark(x: .value("Month", point.month, unit: .month), y: .value("Net", point.net))
                        .foregroundStyle(.primary)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .symbol(Circle())
                }
                .chartLegend(.hidden)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                        AxisValueLabel(format: .dateTime.month(.narrow))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine().foregroundStyle(.primary.opacity(0.08))
                        AxisValueLabel {
                            if let amount = value.as(Int.self) {
                                Text(SekebunFormatters.compactRupiah(amount))
                                    .font(.caption2.monospacedDigit())
                            }
                        }
                    }
                }
                .chartXSelection(value: $selectedMonth)
                .frame(height: 150)
                .accessibilityLabel("Twelve-month farm cashflow")
                .accessibilityValue(cashflowSummary)

                Text(cashflowInsight)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(
                Color(uiColor: .secondarySystemBackground),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
        }
    }

    private var selectedPoint: MonthlyCashflowPoint? {
        guard let selectedMonth else { return nil }
        return cashflow.min {
            abs($0.month.timeIntervalSince(selectedMonth)) < abs($1.month.timeIntervalSince(selectedMonth))
        }
    }

    private var cashflowSummary: String {
        let revenue = cashflow.map(\.revenue).reduce(0, +)
        let costs = cashflow.map(\.costs).reduce(0, +)
        return "Twelve-month revenue \(SekebunFormatters.rupiah(revenue)); costs \(SekebunFormatters.rupiah(costs)); net \(SekebunFormatters.rupiah(revenue - costs))."
    }

    private var cashflowInsight: String {
        guard let latest = cashflow.last else { return "Confirmed sales and costs will appear here." }
        let monthActivities = activities.filter {
            FarmAnalytics.localCalendar.isDate($0.date, equalTo: latest.month, toGranularity: .month)
        }
        let leadingCrop = orderedCrops.max { lhs, rhs in
            revenue(for: lhs, in: monthActivities) < revenue(for: rhs, in: monthActivities)
        }
        let net = "\(latest.net >= 0 ? "+" : "")\(SekebunFormatters.compactRupiah(latest.net))"
        guard let leadingCrop, revenue(for: leadingCrop, in: monthActivities) > 0 else {
            return "Net \(net) this month from confirmed farm records."
        }
        return "Net \(net) this month, driven by \(leadingCrop.type.displayName.lowercased()) sales."
    }

    private func revenue(for crop: Crop, in source: [Activity]) -> Int {
        source.filter { $0.cropID == crop.id }.reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) }
    }

    private var recentSection: some View {
        DashboardModule(title: "Recent evidence", trailing: nil) {
            VStack(spacing: 0) {
                ForEach(Array(recentActivities.enumerated()), id: \.element.id) { index, activity in
                    if let cropID = activity.cropID, let crop = crops.first(where: { $0.id == cropID }) {
                        NavigationLink {
                            CropDetailView(crop: crop)
                        } label: {
                            RecentActivityRow(activity: activity)
                        }
                        .buttonStyle(.plain)
                    } else {
                        RecentActivityRow(activity: activity)
                    }
                    if index < recentActivities.count - 1 { Divider().padding(.leading, 48) }
                }
            }
            .background(
                Color(uiColor: .secondarySystemBackground),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
        }
    }

    private func makeAttentionActions(from items: [AttentionItem]) -> [TodayAttentionAction] {
        let receivables = items.filter { $0.reason == .receivable }
        var output: [TodayAttentionAction] = []

        if receivables.count > 1 {
            let total = receivables.compactMap { unpaidActivity(for: $0)?.totalValue }.reduce(0, +)
            let cropNames = receivables.map(\.cropName).joined(separator: " and ")
            output.append(
                TodayAttentionAction(
                    id: "grouped-receivables",
                    kind: .groupedReceivables(receivables),
                    severity: .urgent,
                    title: "\(receivables.count) unpaid sales · \(SekebunFormatters.compactRupiah(total)) outstanding",
                    context: "\(cropNames) · follow up today"
                )
            )
        } else if let receivable = receivables.first {
            output.append(action(for: receivable))
        }

        output.append(contentsOf: items.filter { $0.reason != .receivable }.map(action(for:)))
        return output
    }

    private func action(for item: AttentionItem) -> TodayAttentionAction {
        let date = item.evidenceDate.map { SekebunFormatters.shortDate.string(from: $0) } ?? "No evidence"
        switch item.reason {
        case .receivable:
            let amount = unpaidActivity(for: item)?.totalValue ?? 0
            return .init(
                id: item.id,
                kind: .single(item),
                severity: item.severity,
                title: "Collect \(SekebunFormatters.compactRupiah(amount)) — \(item.cropName.lowercased()) sale unpaid",
                context: "\(unpaidActivity(for: item)?.evidence?.sender ?? item.cropName) · \(date)"
            )
        case .lowConfidence:
            return .init(
                id: item.id,
                kind: .single(item),
                severity: item.severity,
                title: "Confirm \(item.cropName.lowercased()) field report — photo needed",
                context: "Low-confidence evidence · \(date)"
            )
        case .staleEvidence:
            let freshness = SekebunFormatters.freshness(from: item.evidenceDate, relativeTo: DemoClock.asOf).lowercased()
            return .init(
                id: item.id,
                kind: .single(item),
                severity: item.severity,
                title: "Check \(item.cropName.lowercased()) evidence — last report \(freshness)",
                context: "Field follow-up · \(date)"
            )
        case .fertilizerDue:
            return .init(
                id: item.id,
                kind: .single(item),
                severity: item.severity,
                title: "Fertilizer required — oil palm",
                context: "60 ha round due · \(date)"
            )
        case .pruningDue:
            return .init(
                id: item.id,
                kind: .single(item),
                severity: item.severity,
                title: "Pruning required — durian",
                context: "Before fruit set · \(date)"
            )
        }
    }

    private func unpaidActivity(for item: AttentionItem) -> Activity? {
        activities.first { "receivable-\($0.id.uuidString)" == item.id }
    }

    private func cropOrder(_ type: CropType) -> Int {
        switch type {
        case .sawit: 0
        case .durian: 1
        case .kopi: 2
        case .padi: 3
        }
    }

    private func adjustedCashflowPoint(_ point: MonthlyCashflowPoint?) -> MonthlyCashflowPoint? {
        guard
            let point,
            let amount = cascadeAmountToReveal,
            let cropID = cascadeCropID,
            let activityID = cascadeActivityID,
            let month = cascadeMonth,
            FarmAnalytics.localCalendar.isDate(point.month, equalTo: month, toGranularity: .month),
            activities.contains(where: { $0.id == activityID && $0.cropID == cropID })
        else { return point }

        return MonthlyCashflowPoint(
            month: point.month,
            revenue: max(0, point.revenue - amount),
            costs: point.costs
        )
    }

    private func playConfirmationCascade(_ event: ConfirmationCascadeEvent) {
        cascadeTask?.cancel()
        cascadeTask = Task { @MainActor in
            if let cropID = event.cropID {
                if reduceMotion {
                    pulsingCropID = cropID
                } else {
                    withAnimation(.easeInOut(duration: 0.22)) { pulsingCropID = cropID }
                }
            }

            if let amount = event.amount, amount > 0 {
                cascadeAmountToReveal = amount
                cascadeCropID = event.cropID
                cascadeActivityID = event.activityID
                cascadeMonth = event.month
            }

            try? await Task.sleep(for: reduceMotion ? .milliseconds(80) : .milliseconds(360))
            guard !Task.isCancelled else { return }
            if reduceMotion {
                pulsingCropID = nil
                cascadeAmountToReveal = nil
                cascadeCropID = nil
                cascadeActivityID = nil
                cascadeMonth = nil
            } else {
                withAnimation(.smooth(duration: 0.42)) {
                    pulsingCropID = nil
                    cascadeAmountToReveal = nil
                    cascadeCropID = nil
                    cascadeActivityID = nil
                    cascadeMonth = nil
                }
            }
        }
    }
}

private enum TodayFormatters {
    static let heroDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter
    }()

    static let month: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "MMMM"
        return formatter
    }()
}

private struct DashboardModule<Content: View>: View {
    let title: String
    let trailing: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                if let trailing {
                    Text(trailing)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            content
        }
    }
}

private struct TodayAttentionAction: Identifiable {
    enum Kind {
        case groupedReceivables([AttentionItem])
        case single(AttentionItem)
    }

    let id: String
    let kind: Kind
    let severity: AttentionSeverity
    let title: String
    let context: String

    var isGrouped: Bool {
        if case .groupedReceivables = kind { return true }
        return false
    }
}

private struct AttentionActionLabel: View {
    let action: TodayAttentionAction
    var disclosureExpanded: Bool? = nil

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(action.severity.tint)
                .frame(width: 8, height: 8)
                .frame(width: 24, height: 44)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(action.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(action.context)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)
            Image(systemName: disclosureExpanded == nil ? "chevron.right" : "chevron.down")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .rotationEffect(.degrees(disclosureExpanded == true ? 0 : (disclosureExpanded == false ? -90 : 0)))
                .frame(width: 20, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct ReceivableDetailLabel: View {
    let item: AttentionItem
    let amount: Int?
    let sender: String?

    var body: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: 24, height: 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.cropName)
                    .font(.footnote.weight(.semibold))
                Text("\(sender ?? "Field report") · \(SekebunFormatters.compactRupiah(amount ?? 0))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
    }
}

private extension AttentionSeverity {
    var tint: Color {
        switch self {
        case .urgent: .red
        case .warning: .orange
        case .info: .blue
        }
    }
}

private struct TodaySeasonStack: View {
    let crops: [Crop]
    let pulsingCropID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(crops.enumerated()), id: \.element.id) { index, crop in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: crop.type.symbolName)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(crop.type.accentColor)
                            .frame(width: 20)
                            .accessibilityHidden(true)
                        Text(crop.name)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text(crop.type.currentSeasonLabel)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.trailing)
                    }
                    SeasonBandView(
                        cropType: crop.type,
                        size: .mini,
                        showsNowLabel: index == 0,
                        isPulsing: pulsingCropID == crop.id
                    )
                    .padding(.leading, 28)
                }
            }

            SeasonBandLegend()
                .padding(.top, 2)
        }
    }
}

private struct CashMetric: View {
    let label: String
    let value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(SekebunFormatters.compactRupiah(value))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }
}

private struct RecentActivityRow: View {
    let activity: Activity

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: activity.activityType.symbolName)
                .font(.subheadline)
                .frame(width: 24, height: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.activityType.displayName)
                    .font(.subheadline.weight(.semibold))
                Text(activity.notes ?? "Confirmed field update")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 3) {
                Text("Confirmed")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.12), in: Capsule())
                Text(SekebunFormatters.shortDate.string(from: activity.date))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct AttentionListSheet: View {
    let actions: [TodayAttentionAction]
    let crops: [Crop]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(actions) { action in
                    switch action.kind {
                    case .groupedReceivables(let items):
                        Section(action.title) {
                            ForEach(items) { item in
                                if let crop = crops.first(where: { $0.id == item.cropID }) {
                                    NavigationLink {
                                        CropDetailView(crop: crop)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Collect from \(item.cropName.lowercased())")
                                                .font(.subheadline.weight(.semibold))
                                            Text(item.detail)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    case .single(let item):
                        if let crop = crops.first(where: { $0.id == item.cropID }) {
                            NavigationLink {
                                CropDetailView(crop: crop)
                            } label: {
                                AttentionActionLabel(action: action)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Needs attention")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
