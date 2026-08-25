import Charts
import SwiftData
import SwiftUI

/// The owner opens this to answer one question: what needs me right now?
///
/// Order is deliberate — who this farm is, what needs a decision, how the money is
/// moving, where each crop sits in its year, and finally the record trail. One
/// component owns the attention list so the screen never argues with itself.
struct TodayView: View {
    @Query(sort: \Farm.createdAt) private var allFarms: [Farm]
    @Query(sort: \Crop.createdAt) private var allCrops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var allActivities: [Activity]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedMonth: Date?
    @State private var expandedAttention = false
    @State private var pulsingCropID: UUID?
    @State private var cascadeAmountToReveal: Int?
    @State private var cascadeCropID: UUID?
    @State private var cascadeActivityID: UUID?
    @State private var cascadeMonth: Date?
    @State private var cascadeTask: Task<Void, Never>?

    let activeFarmID: UUID?
    let onSelectTab: (AppTab) -> Void
    let onCapture: (CapturePrefill?) -> Void

    init(
        activeFarmID: UUID?,
        onSelectTab: @escaping (AppTab) -> Void = { _ in },
        onCapture: @escaping (CapturePrefill?) -> Void = { _ in }
    ) {
        self.activeFarmID = activeFarmID
        self.onSelectTab = onSelectTab
        self.onCapture = onCapture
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
    private var recentActivities: [Activity] { Array(activities.prefix(3)) }
    private var attentionActions: [AttentionAction] {
        AttentionPresentation.actions(
            items: RulesEngine.needsAttention(activities: activities, crops: crops, asOf: DemoClock.asOf),
            activities: activities,
            asOf: DemoClock.asOf
        )
    }
    private var cashflow: [MonthlyCashflowPoint] {
        FarmAnalytics.monthlyCashflow(activities: activities, through: DemoClock.asOf)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                if let farm {
                    identityHeader(farm)
                        .sekebunEntrance(0)
                    DecisionStack(
                        actions: attentionActions,
                        isExpanded: $expandedAttention,
                        freshness: latestFreshness,
                        onOpen: openDestination,
                        onRecordPayment: recordPayment
                    )
                    .sekebunEntrance(1)
                    .sekebunScrollDepth()
                    pulseStrip
                        .sekebunEntrance(2)
                        .sekebunScrollDepth()
                    seasonSection
                        .sekebunEntrance(3)
                        .sekebunScrollDepth()
                    cashflowSection
                        .sekebunEntrance(4)
                        .sekebunScrollDepth()
                    ledgerSection
                        .sekebunEntrance(5)
                        .sekebunScrollDepth()
                } else {
                    ContentUnavailableView(
                        "Select a farm",
                        systemImage: "square.stack.3d.up.slash",
                        description: Text("Choose a farm from the menu above to see its confirmed records and decisions.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 520)
                }
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.top, 2)
            .padding(.bottom, ShellChromeMetrics.barLift(isCompact: false) + 24)
        }
        .sekebunChromeScroll()
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivityConfirmed)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            playConfirmationCascade(event)
        }
        .onDisappear {
            cascadeTask?.cancel()
            cascadeTask = nil
        }
        .onChange(of: activeFarmID) { cancelConfirmationCascade() }
        .sensoryFeedback(SekebunHaptic.detent, trigger: selectedPoint?.month)
        .sensoryFeedback(SekebunHaptic.disclosure, trigger: expandedAttention)
    }

    // MARK: - Identity

    /// The farm name is in the navigation bar, so this is only what the name cannot
    /// say: the date, and how much is waiting. Three stacked lines of identity above
    /// the first card was a quarter of the screen spent on nothing actionable.
    private func identityHeader(_ farm: Farm) -> some View {
        HStack(spacing: 5) {
            Text(TodayFormatters.meta.string(from: DemoClock.asOf))
                .font(SekebunTypography.caption)
                .foregroundStyle(.secondary)
            if farm.isDemo {
                Text("DEMO")
                    .font(SekebunTypography.chip)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(farm.displayName). \(TodayFormatters.meta.string(from: DemoClock.asOf)).")
    }

    private var latestFreshness: String {
        SekebunFormatters.freshness(from: activities.map(\.date).max(), relativeTo: DemoClock.asOf)
    }

    // MARK: - Pulse

    /// Three numbers that describe the whole farm: what it earned, what it is owed,
    /// and how current the evidence behind both is.
    private var pulseStrip: some View {
        let outstanding = RulesEngine.outstandingReceivableActivities(
            activities: activities,
            crops: crops,
            asOf: DemoClock.asOf
        ).reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) }

        return HStack(spacing: 0) {
            SekebunStatTile(
                label: "Net",
                money: rollingNet,
                valueTint: rollingNet < 0 ? SekebunVisualLanguage.signal : SekebunVisualLanguage.inflow,
                showsPositiveSign: true,
                isCompact: true
            )
            divider
            SekebunStatTile(
                label: "Unpaid",
                money: outstanding,
                valueTint: outstanding > 0 ? SekebunVisualLanguage.signal : .primary,
                isCompact: true
            )
            divider
            SekebunStatTile(
                label: "Evidence",
                value: latestFreshness,
                isCompact: true
            )
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 11)
        .sekebunPanel()
    }

    private var divider: some View {
        Rectangle()
            .fill(SekebunVisualLanguage.rule)
            .frame(width: 0.5, height: 34)
            .accessibilityHidden(true)
    }

    private func signedMoney(_ amount: Int) -> String {
        amount > 0 ? "+" + SekebunFormatters.money(amount) : SekebunFormatters.money(amount)
    }

    /// A rolling window rather than the calendar month: opening the app on the first
    /// of a month should not report that the farm earned nothing.
    private var rollingNet: Int {
        let calendar = FarmAnalytics.localCalendar
        let start = calendar.date(byAdding: .day, value: -30, to: DemoClock.asOf) ?? DemoClock.asOf
        let window = activities.filter { $0.date >= start && $0.date <= DemoClock.asOf }
        let revenue = window.reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) }
        let costs = window.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
        return revenue - costs
    }

    // MARK: - Seasons

    private var seasonSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Seasons")
            VStack(alignment: .leading, spacing: 10) {
                ForEach(crops) { crop in
                    CropSeasonRow(crop: crop, isPulsing: pulsingCropID == crop.id)
                }
            }
            .padding(12)
            .sekebunCard()
        }
    }

    // MARK: - Cashflow

    private var cashflowSection: some View {
        let focus = adjustedCashflowPoint(selectedPoint ?? latestActivePoint)
        return VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Cashflow") {
                Text(focus.map { TodayFormatters.shortMonth.string(from: $0.month) } ?? "12 months")
                    .font(SekebunTypography.provenance.monospacedDigit())
                    .foregroundStyle(SekebunVisualLanguage.accent)
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 0) {
                    SekebunStatTile(label: "Money in", money: focus?.revenue ?? 0, valueTint: SekebunVisualLanguage.inflow, isCompact: true)
                    divider
                    SekebunStatTile(label: "Money out", money: focus?.costs ?? 0, valueTint: SekebunVisualLanguage.outflow, isCompact: true)
                    divider
                    SekebunStatTile(
                        label: "Net",
                        money: focus?.net ?? 0,
                        valueTint: (focus?.net ?? 0) < 0 ? SekebunVisualLanguage.signal : .primary,
                        showsPositiveSign: true,
                        isCompact: true
                    )
                }

                HStack(spacing: 12) {
                    cashflowLegend(color: SekebunVisualLanguage.inflow, title: "Money in")
                    cashflowLegend(color: SekebunVisualLanguage.outflow, title: "Money out")
                    cashflowLegend(color: .primary, title: "Net")
                }

                Chart(cashflow) { point in
                    BarMark(x: .value("Month", point.month, unit: .month), y: .value("Money in", point.revenue))
                        .foregroundStyle(
                            isSelectedMonth(point.month)
                                ? SekebunVisualLanguage.monthSelection
                                : SekebunVisualLanguage.inflow.opacity(0.9)
                        )
                    BarMark(x: .value("Month", point.month, unit: .month), y: .value("Money out", -point.costs))
                        .foregroundStyle(
                            isSelectedMonth(point.month)
                                ? SekebunVisualLanguage.monthSelection.opacity(0.55)
                                : SekebunVisualLanguage.outflow.opacity(0.9)
                        )
                    LineMark(x: .value("Month", point.month, unit: .month), y: .value("Net", point.net))
                        .foregroundStyle(.primary)
                        .lineStyle(StrokeStyle(lineWidth: 1.6))
                }
                .chartLegend(.hidden)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month, count: 3)) { _ in
                        AxisValueLabel(format: .dateTime.month(.narrow))
                            .font(SekebunTypography.provenance)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine().foregroundStyle(.primary.opacity(0.06))
                        AxisValueLabel {
                            if let amount = value.as(Int.self) {
                                Text(SekebunFormatters.money(amount))
                                    .font(SekebunTypography.provenance)
                            }
                        }
                    }
                }
                .chartXSelection(value: $selectedMonth)
                .frame(height: 120)
                .accessibilityLabel("Twelve-month farm cashflow")
                .accessibilityValue(cashflowSummary)

                NavigationLink {
                    MonthlyReviewView(activeFarmID: activeFarmID)
                } label: {
                    HStack(spacing: 4) {
                        Text("Monthly review")
                        Image(systemName: "arrow.right")
                    }
                    .font(SekebunTypography.provenance.weight(.semibold))
                    .foregroundStyle(SekebunVisualLanguage.accent)
                    .frame(minHeight: SekebunVisualLanguage.minimumTapTarget, alignment: .leading)
                }
                .accessibilityHint("Shows this farm's confirmed monthly records")
            }
            .padding(12)
            .sekebunCard()
        }
    }

    private func cashflowLegend(color: Color, title: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(title)
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func isSelectedMonth(_ month: Date) -> Bool {
        guard let selected = selectedPoint?.month else { return false }
        return FarmAnalytics.localCalendar.isDate(month, equalTo: selected, toGranularity: .month)
    }

    private var selectedPoint: MonthlyCashflowPoint? {
        guard let selectedMonth else { return nil }
        return cashflow.min {
            abs($0.month.timeIntervalSince(selectedMonth)) < abs($1.month.timeIntervalSince(selectedMonth))
        }
    }

    /// Leading with the calendar's latest month reports three zeroes for anyone who
    /// opens the app before the month's first record. The most recent month that
    /// actually has money in it is the honest summary, and the label names it.
    private var latestActivePoint: MonthlyCashflowPoint? {
        cashflow.last { $0.revenue != 0 || $0.costs != 0 } ?? cashflow.last
    }

    private var cashflowSummary: String {
        let revenue = cashflow.map(\.revenue).reduce(0, +)
        let costs = cashflow.map(\.costs).reduce(0, +)
        return "Twelve-month revenue \(SekebunFormatters.moneyExact(revenue)); "
            + "costs \(SekebunFormatters.moneyExact(costs)); "
            + "net \(SekebunFormatters.moneyExact(revenue - costs))."
    }

    // MARK: - Ledger

    private var ledgerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SekebunSectionLabel("Ledger") {
                Button {
                    onSelectTab(.inbox)
                } label: {
                    HStack(spacing: 3) {
                        Text("Open inbox")
                        Image(systemName: "arrow.right")
                    }
                    .font(SekebunTypography.provenance.weight(.semibold))
                    .foregroundStyle(SekebunVisualLanguage.accent)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                ForEach(Array(recentActivities.enumerated()), id: \.element.id) { index, activity in
                    if index > 0 { SekebunRule(leadingInset: 32) }
                    recordRow(activity)
                }
                if recentActivities.isEmpty {
                    Text("Confirmed records will appear here.")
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
    private func recordRow(_ activity: Activity) -> some View {
        let row = SekebunLedgerRow(
            systemImage: activity.activityType.symbolName,
            title: activity.activityType.displayName,
            subtitle: SekebunText.withoutFixtureTag(activity.notes),
            amount: recordAmount(activity),
            provenance: SekebunFormatters.day(activity.date, relativeTo: DemoClock.asOf),
            tint: cropTint(for: activity)
        )

        if let cropID = activity.cropID, let crop = crops.first(where: { $0.id == cropID }) {
            NavigationLink { CropDetailView(crop: crop) } label: { row }
                .buttonStyle(SekebunPressStyle())
        } else {
            row
        }
    }

    private func recordAmount(_ activity: Activity) -> String? {
        if let total = activity.totalValue { return SekebunFormatters.money(total) }
        if let quantity = activity.quantity, activity.unit?.lowercased() == "kg" {
            return SekebunFormatters.weight(kilograms: quantity)
        }
        if let quantity = activity.quantity, let unit = activity.unit {
            return quantity.formatted(.number.precision(.fractionLength(0...1))) + " " + unit
        }
        return nil
    }

    private func cropTint(for activity: Activity) -> Color {
        guard let cropID = activity.cropID,
              let crop = crops.first(where: { $0.id == cropID })
        else { return .secondary }
        return crop.type.accentColor
    }

    // MARK: - Actions

    private func openDestination(_ action: AttentionAction) {
        onSelectTab(.kebun)
    }

    private func recordPayment(_ follow: PaymentFollowUp) {
        onCapture(
            CapturePrefill(
                cropID: follow.cropID,
                cropName: follow.cropName,
                activityType: .transferMoney,
                suggestedText: follow.suggestedText
            )
        )
    }

    // MARK: - Confirmation cascade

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
        guard event.belongs(to: activeFarmID) else { return }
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
            guard event.belongs(to: activeFarmID) else {
                clearConfirmationCascade()
                return
            }
            if reduceMotion {
                clearConfirmationCascade()
            } else {
                withAnimation(.smooth(duration: 0.42)) { clearConfirmationCascade() }
            }
        }
    }

    private func cancelConfirmationCascade() {
        cascadeTask?.cancel()
        cascadeTask = nil
        clearConfirmationCascade()
    }

    private func clearConfirmationCascade() {
        pulsingCropID = nil
        cascadeAmountToReveal = nil
        cascadeCropID = nil
        cascadeActivityID = nil
        cascadeMonth = nil
    }
}

// MARK: - Decision stack

/// One grouped list owns every outstanding decision. Mark paid sits on the unpaid
/// row; the rest of the farm is not restated as a second visual language.
private struct DecisionStack: View {
    let actions: [AttentionAction]
    @Binding var isExpanded: Bool
    let freshness: String
    let onOpen: (AttentionAction) -> Void
    let onRecordPayment: (PaymentFollowUp) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var collapsedLimit: Int { 3 }
    private var visibleActions: [AttentionAction] {
        isExpanded ? actions : Array(actions.prefix(collapsedLimit))
    }

    var body: some View {
        if actions.isEmpty {
            clearState
        } else {
            VStack(alignment: .leading, spacing: 0) {
                SekebunSectionLabel("Needs attention", systemImage: "circle.dashed") {
                    SekebunCountBadge(
                        count: actions.count,
                        tint: actions.contains(where: \.isUrgent)
                            ? SekebunVisualLanguage.signal
                            : SekebunVisualLanguage.accent
                    )
                }
                .padding(.bottom, 8)

                ForEach(Array(visibleActions.enumerated()), id: \.element.id) { index, action in
                    if index > 0 { SekebunRule(leadingInset: 34) }
                    DecisionRow(
                        action: action,
                        isLead: index == 0,
                        onOpen: { onOpen(action) },
                        onRecordPayment: onRecordPayment
                    )
                }

                if actions.count > collapsedLimit {
                    SekebunRule()
                    Button {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.21)) {
                            isExpanded.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(isExpanded ? "Show less" : "All \(actions.count) items")
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(SekebunTypography.provenance.weight(.semibold))
                        .foregroundStyle(SekebunVisualLanguage.accent)
                        .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .sekebunPanel(cornerRadius: SekebunVisualLanguage.sheetCorner)
            // `.contain` keeps this a container: without it the identifier
            // propagates onto every child and each row reports the stack's name.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("today-decision-stack")
        }
    }

    /// Nothing outstanding is a real state, not an empty one — it reports the farm
    /// is current and how recently that was proven.
    private var clearState: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(SekebunVisualLanguage.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Records current")
                    .font(SekebunTypography.rowTitle)
                Text("Nothing needs a decision · last evidence \(freshness)")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(minHeight: 46)
        .sekebunPanel(cornerRadius: SekebunVisualLanguage.sheetCorner)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Records current. Nothing needs a decision.")
        .accessibilityIdentifier("today-decision-stack")
    }
}

/// One grouped-list row. Unpaid sales carry Mark paid; everything else is a status.
private struct DecisionRow: View {
    let action: AttentionAction
    var isLead = false
    let onOpen: () -> Void
    let onRecordPayment: (PaymentFollowUp) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Button(action: onOpen) {
                HStack(spacing: 10) {
                    SekebunGlyphWell(
                        systemImage: action.symbolName,
                        tint: action.isUrgent ? SekebunVisualLanguage.signal : .secondary,
                        wash: action.isUrgent
                            ? SekebunVisualLanguage.signalWash
                            : Color.primary.opacity(0.06),
                        size: 28
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text(styledTitle)
                            .font(isLead ? SekebunTypography.rowTitleStrong : SekebunTypography.rowTitle)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(action.context)
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(SekebunPressStyle())
            .accessibilityLabel("\(action.title). \(action.context)")
            .accessibilityIdentifier(isLead ? "today-lead-decision" : "today-decision-\(action.id)")

            if let payment = action.payment {
                Button { onRecordPayment(payment) } label: {
                    Text("Mark paid")
                        .font(SekebunTypography.chip)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(SekebunVisualLanguage.signal, in: Capsule())
                }
                .buttonStyle(SekebunPressStyle())
                .accessibilityIdentifier("today-mark-paid")
                .accessibilityHint("Records a payment against this sale after you confirm it")
            } else if let highlight = action.highlight {
                Text(highlight)
                    .font(SekebunTypography.metricCompact)
                    .foregroundStyle(action.isUrgent ? SekebunVisualLanguage.signal : .secondary)
                    .lineLimit(1)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 7)
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
    }

    private var styledTitle: AttributedString {
        var text = AttributedString(isLead ? action.title : action.rowTitle)
        if let highlight = action.highlight, let range = text.range(of: highlight) {
            text[range].foregroundColor = SekebunVisualLanguage.signal
        }
        return text
    }
}

// MARK: - Season row

private struct CropSeasonRow: View {
    let crop: Crop
    let isPulsing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: crop.type.symbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(crop.type.accentColor)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                Text(crop.type.shortName)
                    .font(SekebunTypography.provenance.weight(.semibold))
                Spacer(minLength: 6)
                Text(crop.type.currentSeasonLabel)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            SeasonBandView(cropType: crop.type, size: .mini, isPulsing: isPulsing)
                .padding(.leading, 20)
        }
    }
}

// MARK: - Formatters

private enum TodayFormatters {
    static let meta: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter
    }()

    static let shortMonth: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_ID")
        formatter.dateFormat = "MMM"
        return formatter
    }()
}
