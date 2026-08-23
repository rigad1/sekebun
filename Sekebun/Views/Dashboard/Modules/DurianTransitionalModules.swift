import Charts
import SwiftUI

// Durian's establishment screen exactly as it shipped, registered in the catalog so
// the module registry can render it without changing a pixel. CP-C replaces these
// three with the generalized `milestone`, `costBreakdown`, `pestWatch`, and
// `observationSeasonality` modules; until then they are marked non-proposable so no
// compiled dashboard can select them.

/// Where the investment sits between its first record and its expected first harvest.
///
/// The bar used to be `width * 0.56` — a literal drawn as if it were a measurement,
/// with "2024", "Year 2" and "~2027" typed beside it. It now spans the earliest
/// confirmed record to the crop's estimated harvest date, and when that estimate is
/// missing it says so instead of inventing a position.
struct DurianJourneyModule: View {
    let context: CropDashboardContext

    private var crop: Crop { context.crop }
    private var firstRecord: Date? { context.activities.map(\.date).min() }
    private var estimatedHarvest: Date? { crop.estimatedHarvestDate }

    private var progress: Double? {
        guard let firstRecord, let estimatedHarvest, estimatedHarvest > firstRecord else { return nil }
        let elapsed = context.asOf.timeIntervalSince(firstRecord)
        let total = estimatedHarvest.timeIntervalSince(firstRecord)
        return min(1, max(0, elapsed / total))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("When does this investment produce?")
                    .font(SekebunTypography.rowTitle)
                Text("First record → today → estimated first harvest")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            }

            if let progress, let firstRecord, let estimatedHarvest {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary).frame(height: 6)
                        Capsule()
                            .fill(crop.type.accentColor.opacity(0.78))
                            .frame(width: proxy.size.width * progress, height: 6)
                        Circle()
                            .fill(crop.type.accentColor)
                            .frame(width: 12, height: 12)
                            .offset(x: proxy.size.width * progress - 6)
                    }
                }
                .frame(height: 12)

                HStack(alignment: .top) {
                    JourneyTick(
                        title: "First record",
                        detail: SekebunFormatters.day(firstRecord, relativeTo: context.asOf),
                        alignment: .leading
                    )
                    Spacer()
                    JourneyTick(
                        title: "Today",
                        detail: progress.formatted(.percent.precision(.fractionLength(0))) + " through",
                        alignment: .center
                    )
                    Spacer()
                    JourneyTick(
                        title: "Est. first harvest",
                        detail: SekebunFormatters.day(estimatedHarvest, relativeTo: context.asOf),
                        alignment: .trailing
                    )
                }
            } else {
                Text(
                    estimatedHarvest == nil
                        ? "No first-harvest estimate has been recorded for this block yet."
                        : "No field records yet, so there is nothing to measure progress from."
                )
                .font(SekebunTypography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
    }
}

struct DurianCostsModule: View {
    let context: CropDashboardContext

    private var segments: [DurianCostSegment] {
        let calendar = FarmAnalytics.localCalendar
        return context.ledgers.flatMap { ledger -> [DurianCostSegment] in
            let matches = context.activities.filter {
                calendar.isDate($0.date, equalTo: ledger.month, toGranularity: .month)
            }
            return DurianCostCategory.allCases.map { category in
                DurianCostSegment(
                    month: ledger.month,
                    category: category,
                    value: matches
                        .filter { $0.activityType == category.activityType }
                        .reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
                )
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Where is the money going?")
                    .font(SekebunTypography.rowTitle)
                Text("Monthly investment by category · IDR · 12 months")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(segments) { segment in
                BarMark(
                    x: .value("Month", segment.month, unit: .month),
                    y: .value("Cost", segment.value)
                )
                .foregroundStyle(segment.category.tint)
            }
            .chartLegend(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month, count: 3)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let amount = value.as(Int.self) {
                            Text(SekebunFormatters.money(amount))
                        }
                    }
                }
            }
            .frame(height: 176)

            HStack(spacing: 11) {
                ForEach(DurianCostCategory.allCases) { category in
                    Label(category.label, systemImage: category.symbol)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(category.tint)
                }
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Where is the money going?")
        .accessibilityValue(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let total = segments.reduce(0) { $0 + $1.value }
        guard total > 0 else { return "No investment cost recorded in the last 12 months." }
        let byCategory = DurianCostCategory.allCases.map { category -> String in
            let amount = segments.filter { $0.category == category }.reduce(0) { $0 + $1.value }
            return "\(category.label) \(SekebunFormatters.moneyExact(amount))"
        }
        return "Total \(SekebunFormatters.moneyExact(total)) over 12 months. "
            + byCategory.joined(separator: ", ") + "."
    }
}

struct DurianInvestmentModule: View {
    let context: CropDashboardContext

    var body: some View {
        let activities = context.activities
        let invested = activities.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
        let lost = Int(
            activities
                .filter { $0.activityType == .observation && ($0.unit ?? "").contains("lost") }
                .compactMap(\.quantity).reduce(0, +)
        )
        let replaced = Int(
            activities.filter { $0.activityType == .buyInput }
                .compactMap(\.quantity).reduce(0, +)
        )

        return VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Investment & tree health").font(SekebunTypography.rowTitle)
                Text("What have we put in, and what survived?")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 11) {
                InvestmentTile(
                    label: "Invested to date",
                    money: invested,
                    detail: "Expected pre-fruiting cost"
                )
                InvestmentTile(
                    label: "Trees",
                    value: context.crop.treeCount.map { "\($0.formatted()) planted" } ?? "Not recorded",
                    detail: "\(lost) lost · \(replaced) replaced"
                )
            }
            if let item = context.attention.first(where: { $0.reason == .pruningDue || $0.reason == .lowConfidence }) {
                Label(
                    item.reason == .pruningDue
                        ? "Pruning required — form the canopy"
                        : "Confirm recent tree-loss report",
                    systemImage: "exclamationmark.circle.fill"
                )
                .font(SekebunTypography.rowTitle)
                .foregroundStyle(SekebunVisualLanguage.signal)
                .padding(.top, 2)
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
    }
}

// MARK: - Small parts

struct JourneyTick: View {
    let title: String
    let detail: String
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(title).font(SekebunTypography.chip)
            Text(detail)
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

enum DurianCostCategory: String, CaseIterable, Identifiable {
    case fertilizer, labor, treatment, replanting

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var activityType: ActivityType {
        switch self {
        case .fertilizer: .fertilize
        case .labor: .trim
        case .treatment: .spray
        case .replanting: .buyInput
        }
    }

    var symbol: String {
        switch self {
        case .fertilizer: "drop.fill"
        case .labor: "scissors"
        case .treatment: "cross.case.fill"
        case .replanting: "tree.fill"
        }
    }

    /// A single crop hue at four weights. Four unrelated colours would imply four
    /// unrelated meanings; these are all the same thing — money into durian.
    var tint: Color {
        switch self {
        case .fertilizer: SekebunVisualLanguage.durian
        case .labor: SekebunVisualLanguage.durian.opacity(0.72)
        case .treatment: SekebunVisualLanguage.durian.opacity(0.48)
        case .replanting: SekebunVisualLanguage.durian.opacity(0.28)
        }
    }
}

struct DurianCostSegment: Identifiable {
    var id: String { "\(month.timeIntervalSinceReferenceDate)-\(category.rawValue)" }
    let month: Date
    let category: DurianCostCategory
    let value: Int
}

struct InvestmentTile: View {
    let label: String
    var value: String = ""
    var money: Int?
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(SekebunTypography.caption).foregroundStyle(.secondary)
            if let money {
                SekebunMoneyText(
                    amount: money,
                    font: SekebunTypography.metricCompact,
                    markFont: SekebunTypography.provenance
                )
            } else {
                Text(value).font(SekebunTypography.metricCompact)
            }
            Text(detail)
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
        .padding(11)
        .background(
            SekebunVisualLanguage.surfaceSunken,
            in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
