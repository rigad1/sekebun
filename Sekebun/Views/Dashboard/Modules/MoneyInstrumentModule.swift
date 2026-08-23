import Charts
import SwiftUI

/// One frame, one x-axis, two readings.
///
/// Money and harvest were two charts plotting the same twelve months one above the
/// other, which asks the reader to hold two pictures in their head to see that rain
/// moves harvest and harvest moves revenue. Stacked plots sharing a scale, a rain band,
/// and a single scrub line show that chain in one trace.
struct MoneyInstrumentModule: View {
    let context: CropDashboardContext
    @Binding var scrubbed: Date?

    private static let moneyPlotHeight: CGFloat = 156
    private static let harvestPlotHeight: CGFloat = 54

    private var ledgers: [CropMonthLedger] { context.ledgers }
    private var calendar: Calendar { FarmAnalytics.localCalendar }

    private var domain: ClosedRange<Date> {
        let start = ledgers.first?.month ?? context.asOf
        let last = ledgers.last?.month ?? context.asOf
        let end = calendar.date(byAdding: .month, value: 1, to: last) ?? last
        return start...max(end, start.addingTimeInterval(1))
    }

    private var rainySpans: [DateInterval] {
        SawitSeason.rainySpans(across: ledgers.map(\.month), calendar: calendar)
    }

    private var selectedMonth: Date? {
        guard let scrubbed else { return nil }
        return ledgers.last { $0.month <= scrubbed }?.month
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Is this block paying?")
                    .font(SekebunTypography.rowTitle)
                Text("Revenue, field costs and net · touch to read a month")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            }

            moneyPlot
            harvestPlot

            Text("Shaded months are the regional rainy season; rainfall is not recorded here.")
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Is this block paying?")
        .accessibilityValue(accessibilitySummary)
    }

    private var moneyPlot: some View {
        Chart {
            rainMarks
            ForEach(ledgers, id: \.month) { ledger in
                BarMark(
                    x: .value("Month", ledger.month, unit: .month),
                    y: .value("Revenue", ledger.revenue)
                )
                .foregroundStyle(SekebunVisualLanguage.accent.opacity(0.85))

                BarMark(
                    x: .value("Month", ledger.month, unit: .month),
                    y: .value("Field costs", -ledger.recordedCosts)
                )
                // DESIGN.md sets costs at ink 32%. The old `.secondary` at 45% resolved
                // to roughly a sixth of the canvas contrast in dark mode, which left
                // half the chart's meaning effectively invisible.
                .foregroundStyle(Color.primary.opacity(0.32))

                LineMark(
                    x: .value("Month", ledger.month, unit: .month),
                    y: .value("Net recorded", ledger.recordedNet)
                )
                .foregroundStyle(.primary)
                .lineStyle(StrokeStyle(lineWidth: 2.2))
                .symbol(Circle().strokeBorder(lineWidth: 1.6))
            }
            scrubMark
        }
        .chartXScale(domain: domain)
        .chartXAxis(.hidden)
        .chartLegend(.hidden)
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
        .chartXSelection(value: $scrubbed)
        .frame(height: Self.moneyPlotHeight)
    }

    private var harvestPlot: some View {
        Chart {
            rainMarks
            ForEach(ledgers, id: \.month) { ledger in
                BarMark(
                    x: .value("Month", ledger.month, unit: .month),
                    y: .value("Harvest", ledger.harvestedKilograms)
                )
                .foregroundStyle(SekebunVisualLanguage.accent.opacity(0.38))
            }
            scrubMark
        }
        .chartXScale(domain: domain)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: 3)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated))
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 2)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let kilograms = value.as(Double.self) {
                        Text(SekebunFormatters.weight(kilograms: kilograms))
                    }
                }
            }
        }
        .chartXSelection(value: $scrubbed)
        .frame(height: Self.harvestPlotHeight)
    }

    @ChartContentBuilder
    private var rainMarks: some ChartContent {
        ForEach(rainySpans, id: \.start) { span in
            RectangleMark(
                xStart: .value("Rain starts", span.start),
                xEnd: .value("Rain ends", span.end)
            )
            // Ink, not a new hue: the band is context, and a colour here would imply a
            // fifth meaning in a palette that deliberately carries four.
            .foregroundStyle(Color.primary.opacity(0.055))
        }
    }

    @ChartContentBuilder
    private var scrubMark: some ChartContent {
        if let selectedMonth {
            RuleMark(x: .value("Selected", selectedMonth, unit: .month))
                .foregroundStyle(Color.primary.opacity(0.32))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .zIndex(-1)
        }
    }

    /// Derived, not written. The previous summary was a hand-typed sentence about
    /// tonnages that no longer had to match the records it described.
    private var accessibilitySummary: String {
        guard let latest = ledgers.last, !ledgers.isEmpty else {
            return "No recorded months yet."
        }
        let revenue = ledgers.map(\.revenue).reduce(0, +)
        let costs = ledgers.map(\.recordedCosts).reduce(0, +)
        let best = ledgers.max { $0.recordedNet < $1.recordedNet }
        let bestPhrase = best.map {
            " Best month \(SekebunFormatters.monthName.string(from: $0.month)) at "
                + SekebunFormatters.moneyExact($0.recordedNet) + " net."
        } ?? ""
        return "Over \(ledgers.count) months, revenue \(SekebunFormatters.moneyExact(revenue)) "
            + "against recorded costs \(SekebunFormatters.moneyExact(costs))."
            + bestPhrase
            + " Latest month net \(SekebunFormatters.moneyExact(latest.recordedNet))."
    }
}
