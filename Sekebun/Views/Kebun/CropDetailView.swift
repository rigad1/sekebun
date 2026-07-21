import Charts
import SwiftUI
import UIKit

/// The owner opens this to decide when this crop performs and whether it is paying.
struct CropDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let crop: Crop
    @State private var selectedPrefill: CapturePrefill?
    @State private var selectedActivity: Activity?

    private var recentActivities: [Activity] {
        Array(crop.activities.sorted { $0.date > $1.date }.prefix(8))
    }

    private var harvestMonths: [CropMonthMetric] {
        groupedMonths { activity in
            activity.activityType == .harvest ? activity.quantity ?? 0 : 0
        }
    }

    private var moneyMonths: [CropMoneyMetric] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: crop.activities) { calendar.dateInterval(of: .month, for: $0.date)!.start }
        return grouped.keys.sorted().map { month in
            let activities = grouped[month, default: []]
            let revenue = activities.filter { $0.activityType == .sell }.compactMap(\.totalValue).reduce(0, +)
            let costs = activities.filter { [.buyInput, .fertilize, .spray, .trim].contains($0.activityType) }.compactMap(\.totalValue).reduce(0, +)
            return CropMoneyMetric(month: month, revenue: revenue, costs: costs)
        }.suffix(12)
    }

    private var twelveMonthPerformance: [CropMonthlyPoint] {
        FarmAnalytics.monthlyPerformance(
            for: crop.id,
            activities: crop.activities,
            through: CP1Fixtures.asOfDate,
            monthCount: 12
        )
    }

    private var durianCostMonths: [DurianCostMonth] {
        let calendar = FarmAnalytics.localCalendar
        return twelveMonthPerformance.map { point in
            let matches = crop.activities.filter {
                calendar.isDate($0.date, equalTo: point.month, toGranularity: .month)
            }
            return DurianCostMonth(
                month: point.month,
                fertilizer: matches.filter { $0.activityType == .fertilize }.compactMap(\.totalValue).reduce(0, +),
                labor: matches.filter { $0.activityType == .trim }.compactMap(\.totalValue).reduce(0, +),
                treatment: matches.filter { $0.activityType == .spray }.compactMap(\.totalValue).reduce(0, +),
                replanting: matches.filter { $0.activityType == .buyInput }.compactMap(\.totalValue).reduce(0, +)
            )
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                stageHeader
                contextualQuickActions
                switch crop.type {
                case .sawit:
                    sawitKPI
                    sawitMoneyModule
                    sawitRainModule
                    activityTimeline
                case .durian:
                    durianJourneyModule
                    durianCostsModule
                    durianInvestmentModule
                    activityTimeline
                case .kopi, .padi:
                    genericModules
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(crop.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedPrefill) { prefill in
            CaptureReviewFlow(prefill: prefill)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selectedActivity) { activity in
            ActivityRecordSheet(activity: activity, tint: crop.type.accentColor)
        }
        .sensoryFeedback(.selection, trigger: selectedPrefill?.id)
    }

    @ViewBuilder
    private var genericModules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Season rhythm").font(.headline)
            SeasonBandView(cropType: crop.type, size: .medium)
        }
        yieldChart
        moneyChart
        operationFacts
        activityTimeline
    }

    private var stageHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: crop.type.symbolName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(crop.type.accentColor)
                    .frame(width: 46, height: 46)
                    .background(crop.type.accentColor.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(crop.displayBlockLabel).font(.headline)
                    Text(crop.farm?.name ?? "Farm")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Text(crop.type == .durian ? "Growing · Year 2" : crop.currentStage.displayName)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(crop.type.accentColor.opacity(0.15), in: Capsule())
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "arrow.forward.circle.fill")
                    .foregroundStyle(crop.type.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next action").font(.caption).foregroundStyle(.secondary)
                    Text(crop.type.nextAction).font(.body.weight(.semibold))
                }
            }
        }
        .padding(18)
        .background(crop.type.accentColor.opacity(0.11), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var contextualQuickActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                ForEach(quickActions) { action in
                    quickActionButton(action)
                }
            }
            VStack(spacing: 8) {
                ForEach(quickActions) { action in
                    quickActionButton(action)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quick actions")
    }

    private func quickActionButton(_ action: CropQuickAction) -> some View {
        Button {
            selectedPrefill = CapturePrefill(
                cropID: crop.id,
                cropName: crop.name,
                activityType: action.activityType,
                suggestedText: action.suggestedText(crop)
            )
        } label: {
            Label(action.title, systemImage: action.activityType.symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(crop.type.accentColor)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 12)
                .background(crop.type.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(CropQuickActionPressStyle(reduceMotion: reduceMotion))
        .accessibilityHint("Opens a field update with \(crop.name) and \(action.activityType.displayName.lowercased()) preselected")
    }

    private var quickActions: [CropQuickAction] {
        switch crop.type {
        case .sawit:
            [
                CropQuickAction(title: "Log harvest", activityType: .harvest) { crop in
                    "Harvested oil palm TBS in \(crop.displayBlockLabel)."
                },
                CropQuickAction(title: "Mark sale paid", activityType: .transferMoney) { crop in
                    "Payment received for the latest oil palm sale from \(crop.displayBlockLabel)."
                }
            ]
        case .durian:
            [
                CropQuickAction(title: "Log spray", activityType: .spray) { crop in
                    "Sprayed durian trees in \(crop.displayBlockLabel)."
                },
                CropQuickAction(title: "Add observation", activityType: .observation) { crop in
                    "Observed durian trees in \(crop.displayBlockLabel): "
                }
            ]
        case .kopi:
            [
                CropQuickAction(title: "Log harvest", activityType: .harvest) { crop in
                    "Harvested Arabica coffee cherries in \(crop.displayBlockLabel)."
                },
                CropQuickAction(title: "Record sale", activityType: .sell) { crop in
                    "Sold Arabica coffee from \(crop.displayBlockLabel)."
                }
            ]
        case .padi:
            [
                CropQuickAction(title: "Log fertilizer", activityType: .fertilize) { crop in
                    "Applied fertilizer to rice in \(crop.displayBlockLabel)."
                },
                CropQuickAction(title: "Log harvest", activityType: .harvest) { crop in
                    "Harvested rice in \(crop.displayBlockLabel)."
                }
            ]
        }
    }

    private var sawitKPI: some View {
        let latest = twelveMonthPerformance.last ?? CropMonthlyPoint(month: CP1Fixtures.asOfDate, harvestedKilograms: 0, revenue: 0, costs: 0)
        let previous = twelveMonthPerformance.dropLast().last ?? latest
        let fertilizerDue = 60_000_000
        let committedCosts = latest.costs + fertilizerDue
        let netAfterCommitment = latest.revenue - committedCosts
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("This month · Oil palm").font(.headline)
                Text("Recorded activity plus the fertilizer commitment due now").font(.caption).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 6) {
                CropKPI(label: "Harvest", value: "\((latest.harvestedKilograms / 1_000).formatted(.number.precision(.fractionLength(0))))t", delta: delta(latest.harvestedKilograms, previous.harvestedKilograms))
                CropKPI(label: "Revenue", value: SekebunFormatters.compactRupiah(latest.revenue), delta: delta(Double(latest.revenue), Double(previous.revenue)))
                CropKPI(label: "Costs + due", value: SekebunFormatters.compactRupiah(committedCosts), delta: delta(Double(committedCosts), Double(previous.costs)), lowerIsBetter: true)
                CropKPI(label: "After due", value: SekebunFormatters.compactRupiah(netAfterCommitment), delta: delta(Double(netAfterCommitment), Double(previous.net)))
            }
            let costPerKilogram = latest.harvestedKilograms > 0 ? Int(Double(latest.costs) / latest.harvestedKilograms) : 0
            let pricePerKilogram = latest.harvestedKilograms > 0 ? Int(Double(latest.revenue) / latest.harvestedKilograms) : 0
            Text("Recorded cost \(SekebunFormatters.compactRupiah(latest.costs)) (\(SekebunFormatters.compactRupiah(costPerKilogram))/kg) + fertilizer due \(SekebunFormatters.compactRupiah(fertilizerDue)). Normal unit margin is \(SekebunFormatters.compactRupiah(pricePerKilogram - costPerKilogram))/kg.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
    }

    private var sawitMoneyModule: some View {
        ChartModule(
            question: "Is the farm paying?",
            context: "Revenue up · costs down · net line · IDR · 12 months",
            accessibilitySummary: moneySummary
        ) {
            VStack(alignment: .leading, spacing: 12) {
                SeasonBandView(cropType: .sawit, size: .medium)
                Chart {
                    ForEach(twelveMonthPerformance) { point in
                        BarMark(x: .value("Month", point.month, unit: .month), y: .value("Revenue", point.revenue))
                            .foregroundStyle(Color.green.opacity(0.72))
                        BarMark(x: .value("Month", point.month, unit: .month), y: .value("Costs", -point.costs))
                            .foregroundStyle(Color.secondary.opacity(0.45))
                        LineMark(x: .value("Month", point.month, unit: .month), y: .value("Net", point.net))
                            .foregroundStyle(.primary)
                            .lineStyle(StrokeStyle(lineWidth: 2.2))
                            .symbol(Circle())
                    }
                }
                .chartLegend(.hidden)
                .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .chartYAxis { AxisMarks { value in AxisGridLine(); AxisValueLabel { if let amount = value.as(Int.self) { Text(SekebunFormatters.compactRupiah(amount)) } } } }
                .frame(height: 195)
                HStack(spacing: 14) {
                    ChartKey(label: "Revenue", style: .solid)
                    ChartKey(label: "Costs", style: .muted)
                    ChartKey(label: "Net", style: .line)
                }
            }
        }
    }

    private var sawitRainModule: some View {
        let maxValue = max(twelveMonthPerformance.map(\.harvestedKilograms).max() ?? 1, 1)
        let start = SeedData.makeDate(year: 2025, month: 9, day: 1)
        let end = SeedData.makeDate(year: 2026, month: 1, day: 1)
        return ChartModule(
            question: "What does rain do to us?",
            context: "Harvest weight · kg · rainy season shaded",
            accessibilitySummary: "Harvest falls from roughly 40 to 46 tonnes in dry months to 23 to 31 tonnes during the rainy season."
        ) {
            VStack(alignment: .leading, spacing: 9) {
                Chart {
                    RectangleMark(
                        xStart: .value("Rain starts", start), xEnd: .value("Rain ends", end),
                        yStart: .value("Baseline", 0), yEnd: .value("Scale", maxValue * 1.08)
                    )
                    .foregroundStyle(Color.secondary.opacity(0.14))
                    ForEach(twelveMonthPerformance) { point in
                        BarMark(x: .value("Month", point.month, unit: .month), y: .value("Harvest", point.harvestedKilograms))
                            .foregroundStyle(.primary.opacity(0.76))
                    }
                }
                .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .chartYAxis { AxisMarks { value in AxisGridLine(); AxisValueLabel { if let kg = value.as(Double.self) { Text("\((kg / 1_000).formatted(.number.precision(.fractionLength(0))))t") } } } }
                .frame(height: 175)
                Text("Rainy months: slower pickup, fruit rot risk.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var durianJourneyModule: some View {
        ChartModule(
            question: "When does this investment produce?",
            context: "Planted → growing today → expected first fruit",
            accessibilitySummary: "The 320-tree orchard is two years old and pre-fruiting, with first harvest expected around 2027."
        ) {
            VStack(alignment: .leading, spacing: 10) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary).frame(height: 6)
                        Capsule().fill(crop.type.accentColor.opacity(0.78)).frame(width: proxy.size.width * 0.56, height: 6)
                        Circle().fill(crop.type.accentColor).frame(width: 12, height: 12).offset(x: proxy.size.width * 0.56 - 6)
                    }
                }
                .frame(height: 12)
                HStack(alignment: .top) {
                    JourneyTick(title: "Planted", detail: "2024", alignment: .leading)
                    Spacer()
                    JourneyTick(title: "Today", detail: "Year 2", alignment: .center)
                    Spacer()
                    JourneyTick(title: "First fruit", detail: "~2027", alignment: .trailing)
                }
                Text("320 trees, first harvest expected in ~2 years.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var durianCostsModule: some View {
        ChartModule(
            question: "Where is the money going?",
            context: "Monthly investment by category · IDR · 12 months",
            accessibilitySummary: "All Durian activity is expected investment cost; there is no harvest revenue yet."
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Chart(durianCostMonths.flatMap(\.segments)) { segment in
                    BarMark(
                        x: .value("Month", segment.month, unit: .month),
                        y: .value("Cost", segment.value)
                    )
                    .foregroundStyle(segment.category.tint)
                }
                .chartLegend(.hidden)
                .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .chartYAxis { AxisMarks { value in AxisGridLine(); AxisValueLabel { if let amount = value.as(Int.self) { Text(SekebunFormatters.compactRupiah(amount)) } } } }
                .frame(height: 190)
                HStack(spacing: 11) {
                    ForEach(DurianCostCategory.allCases) { category in
                        Label(category.label, systemImage: category.symbol)
                            .font(.caption2).foregroundStyle(category.tint)
                    }
                }
            }
        }
    }

    private var durianInvestmentModule: some View {
        let invested = crop.activities.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
        let lost = Int(crop.activities.filter { $0.activityType == .observation && ($0.unit ?? "").contains("lost") }.compactMap(\.quantity).reduce(0, +))
        let replaced = Int(crop.activities.filter { $0.activityType == .buyInput }.compactMap(\.quantity).reduce(0, +))
        let attention = RulesEngine.needsAttention(activities: crop.activities, crops: [crop], asOf: CP1Fixtures.asOfDate)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Investment & tree health").font(.headline)
                Text("What have we put in, and what survived?").font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                InvestmentTile(label: "Invested to date", value: SekebunFormatters.compactRupiah(invested), detail: "Expected pre-fruiting cost")
                InvestmentTile(label: "Trees", value: "320 planted", detail: "\(lost) lost · \(replaced) replaced")
            }
            if let item = attention.first(where: { $0.reason == .pruningDue || $0.reason == .lowConfidence }) {
                Label(item.reason == .pruningDue ? "Pruning required — form the canopy" : "Confirm recent tree-loss report", systemImage: "exclamationmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                    .padding(.top, 2)
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func delta(_ current: Double, _ previous: Double) -> Double {
        guard previous != 0 else { return current == 0 ? 0 : 1 }
        return (current - previous) / previous
    }

    private var yieldChart: some View {
        ChartModule(
            question: "Best harvest month",
            context: "Harvest yield · kg · last 12 active months",
            accessibilitySummary: yieldSummary
        ) {
            Chart(harvestMonths) { point in
                BarMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Yield (kg)", point.value)
                )
                .foregroundStyle(crop.type.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .accessibilityLabel(point.month.formatted(.dateTime.month(.wide).year()))
                .accessibilityValue("\(point.value.formatted(.number.precision(.fractionLength(0)))) kilograms")
            }
            .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
            .chartYAxisLabel("kg")
            .frame(height: 170)
        }
    }

    private var moneyChart: some View {
        ChartModule(
            question: "How is \(crop.type.displayName.lowercased()) paying?",
            context: "Revenue vs field costs · IDR · latest 12 months",
            accessibilitySummary: moneySummary
        ) {
            Chart {
                ForEach(moneyMonths) { point in
                    BarMark(x: .value("Month", point.month, unit: .month), y: .value("Revenue", point.revenue))
                        .foregroundStyle(crop.type.accentColor)
                    BarMark(x: .value("Month", point.month, unit: .month), y: .value("Costs", -point.costs))
                        .foregroundStyle(.secondary.opacity(0.55))
                }
            }
            .chartLegend(.hidden)
            .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel { if let amount = value.as(Int.self) { Text(SekebunFormatters.compactRupiah(amount)) } }
                }
            }
            .frame(height: 180)
        }
    }

    private var operationFacts: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Operation").font(.headline).padding(.bottom, 8)
            if let area = crop.areaHa { DetailFact(label: "Area", value: area.formatted(.number.precision(.fractionLength(1))) + " ha") }
            if let trees = crop.treeCount { DetailFact(label: "Trees", value: trees.formatted()) }
            if let harvest = crop.estimatedHarvestDate { DetailFact(label: "Estimated harvest", value: SekebunFormatters.fullDate.string(from: harvest)) }
            DetailFact(label: "Evidence", value: SekebunFormatters.freshness(from: recentActivities.first?.date))
        }
    }

    private var activityTimeline: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent evidence").font(.headline)
            if recentActivities.isEmpty {
                ContentUnavailableView("No field updates yet", systemImage: "tray", description: Text("Capture the first field update for \(crop.name)."))
            } else {
                ForEach(recentActivities) { activity in
                    Button {
                        selectedActivity = activity
                    } label: {
                        ActivityDetailRow(activity: activity, tint: crop.type.accentColor)
                    }
                    .buttonStyle(CropEvidencePressStyle(reduceMotion: reduceMotion))
                    .accessibilityHint("Opens the confirmed activity record and source evidence")
                }
            }
        }
    }

    private func groupedMonths(value: (Activity) -> Double) -> [CropMonthMetric] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: crop.activities) { calendar.dateInterval(of: .month, for: $0.date)!.start }
        return grouped.keys.sorted().map { month in
            CropMonthMetric(month: month, value: grouped[month, default: []].map(value).reduce(0, +))
        }.filter { $0.value > 0 }.suffix(12)
    }

    private var yieldSummary: String {
        guard let best = harvestMonths.max(by: { $0.value < $1.value }) else { return "No harvest evidence yet." }
        return "Best month is \(best.month.formatted(.dateTime.month(.wide).year())) at \(best.value.formatted(.number.precision(.fractionLength(0)))) kilograms."
    }

    private var moneySummary: String {
        let revenue = moneyMonths.map(\.revenue).reduce(0, +)
        let costs = moneyMonths.map(\.costs).reduce(0, +)
        return "Latest period revenue \(SekebunFormatters.rupiah(revenue)); costs \(SekebunFormatters.rupiah(costs))."
    }
}

private struct CropQuickAction: Identifiable {
    let title: String
    let activityType: ActivityType
    let suggestedText: (Crop) -> String

    var id: String { title }
}

private struct CropQuickActionPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

private struct CropEvidencePressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

private struct ChartModule<Content: View>: View {
    let question: String
    let context: String
    let accessibilitySummary: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(question).font(.headline)
                Text(context).font(.caption).foregroundStyle(.secondary)
            }
            content
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(question)
        .accessibilityValue(accessibilitySummary)
    }
}

private struct CropMonthMetric: Identifiable {
    var id: Date { month }
    let month: Date
    let value: Double
}

private struct CropMoneyMetric: Identifiable {
    var id: Date { month }
    let month: Date
    let revenue: Int
    let costs: Int
}

private struct CropKPI: View {
    let label: String
    let value: String
    let delta: Double
    var lowerIsBetter = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Text(value).font(.subheadline.weight(.bold)).monospacedDigit().minimumScaleFactor(0.72).lineLimit(1)
            Label(deltaLabel, systemImage: delta >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.caption2.weight(.medium))
                .foregroundStyle(deltaColor)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var deltaLabel: String { abs(delta).formatted(.percent.precision(.fractionLength(0))) }
    private var deltaColor: Color {
        let favorable = lowerIsBetter ? delta <= 0 : delta >= 0
        return favorable ? .green : .secondary
    }
}

private enum ChartKeyStyle: Equatable { case solid, muted, line }

private struct ChartKey: View {
    let label: String
    let style: ChartKeyStyle

    var body: some View {
        HStack(spacing: 5) {
            Group {
                if style == .line {
                    Capsule().fill(.primary).frame(width: 14, height: 2)
                } else {
                    RoundedRectangle(cornerRadius: 2).fill(style == .solid ? Color.green.opacity(0.72) : Color.secondary.opacity(0.45)).frame(width: 10, height: 10)
                }
            }
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }
}

private struct JourneyTick: View {
    let title: String
    let detail: String
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(title).font(.caption.weight(.semibold))
            Text(detail).font(.caption2).foregroundStyle(.secondary).monospacedDigit()
        }
    }
}

private enum DurianCostCategory: String, CaseIterable, Identifiable {
    case fertilizer, labor, treatment, replanting
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .fertilizer: "drop.fill"
        case .labor: "scissors"
        case .treatment: "cross.case.fill"
        case .replanting: "tree.fill"
        }
    }
    var tint: Color {
        switch self {
        case .fertilizer: .green
        case .labor: .blue
        case .treatment: .orange
        case .replanting: .purple
        }
    }
}

private struct DurianCostSegment: Identifiable {
    var id: String { "\(month.timeIntervalSinceReferenceDate)-\(category.rawValue)" }
    let month: Date
    let category: DurianCostCategory
    let value: Int
}

private struct DurianCostMonth {
    let month: Date
    let fertilizer: Int
    let labor: Int
    let treatment: Int
    let replanting: Int
    var segments: [DurianCostSegment] {
        [
            .init(month: month, category: .fertilizer, value: fertilizer),
            .init(month: month, category: .labor, value: labor),
            .init(month: month, category: .treatment, value: treatment),
            .init(month: month, category: .replanting, value: replanting)
        ]
    }
}

private struct InvestmentTile: View {
    let label: String
    let value: String
    let detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline).monospacedDigit()
            Text(detail).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
        .padding(12)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct DetailFact: View {
    let label: String
    let value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.medium).monospacedDigit().multilineTextAlignment(.trailing)
        }
        .font(.subheadline).padding(.vertical, 10)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .combine)
    }
}

private struct ActivityDetailRow: View {
    let activity: Activity
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: activity.activityType.symbolName)
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(activity.activityType.displayName).font(.body.weight(.semibold))
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(SekebunFormatters.shortDate.string(from: activity.date))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Label("Confirmed", systemImage: "checkmark")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(tint)
                    }
                }
                if let quantity = activity.quantity, let unit = activity.unit {
                    Text("\(quantity.formatted(.number.precision(.fractionLength(0...1)))) \(unit)").font(.caption.monospacedDigit())
                }
                if let value = activity.totalValue { Text(SekebunFormatters.rupiah(value)).font(.caption.monospacedDigit().weight(.semibold)) }
                if let notes = activity.notes { Text(notes).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

private struct ActivityRecordSheet: View {
    @Environment(\.dismiss) private var dismiss
    let activity: Activity
    let tint: Color

    var body: some View {
        NavigationStack {
            List {
                Section("Activity") {
                    LabeledContent("Type", value: activity.activityType.displayName)
                    LabeledContent("Date", value: SekebunFormatters.fullDate.string(from: activity.date))
                    if let quantity = activity.quantity, let unit = activity.unit {
                        LabeledContent("Quantity", value: "\(quantity.formatted(.number.precision(.fractionLength(0...1)))) \(unit)")
                            .monospacedDigit()
                    }
                    if let amount = activity.totalValue {
                        LabeledContent("Value", value: SekebunFormatters.rupiah(amount))
                            .monospacedDigit()
                    }
                }

                Section("Verification") {
                    HStack {
                        Text("Outcome")
                        Spacer()
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Confirmed")
                        }
                            .foregroundStyle(tint)
                    }
                    .accessibilityElement(children: .combine)
                    LabeledContent("Confidence", value: activity.confidence.rawValue.capitalized)
                    LabeledContent("Source", value: activity.evidence?.channel == .shareExtension ? "Share extension" : "Sekebun")
                }

                if let evidence = activity.evidence {
                    Section("Source evidence") {
                        if let rawText = evidence.rawText, !rawText.isEmpty {
                            Text(rawText)
                                .font(.subheadline)
                                .textSelection(.enabled)
                        }
                        if let imageData = evidence.imageData, let image = UIImage(data: imageData) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(.primary.opacity(0.10), lineWidth: 1)
                                }
                                .accessibilityLabel("Original source image")
                        }
                    }
                }
            }
            .navigationTitle("Activity record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
