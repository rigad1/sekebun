import Charts
import SwiftUI

/// Where the money went, by category, month by month.
///
/// Generalizes the durian cost chart to every crop. The palette is deliberately not
/// six unrelated hues: these are all the same thing — money leaving the farm — so
/// they are one hue at descending weights, and the legend carries the names.
struct CostBreakdownModule: View {
    let context: CropDashboardContext
    var onSelectSegment: ((CostBreakdownSegment) -> Void)?

    private var breakdown: CostBreakdown {
        CostBreakdownPresentation.breakdown(
            activities: context.activities,
            months: context.ledgers.map(\.month)
        )
    }

    var body: some View {
        let breakdown = self.breakdown
        if breakdown.isEmpty {
            DashboardEmptyState(
                title: "No costs recorded",
                message: ModuleCatalog.entry(for: .costBreakdown)?.emptyState ?? "",
                systemImage: "cart"
            )
        } else {
            chart(breakdown)
        }
    }

    private func chart(_ breakdown: CostBreakdown) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Where is the money going?")
                    .font(SekebunTypography.rowTitle)
                Text("Monthly spend by category · IDR · \(breakdown.months.count) months")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(breakdown.segments) { segment in
                BarMark(
                    x: .value("Month", segment.month, unit: .month),
                    y: .value("Cost", segment.amount)
                )
                .foregroundStyle(tint(for: segment.category, in: breakdown))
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

            legend(breakdown)
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Where is the money going?")
        .accessibilityValue(accessibilitySummary(breakdown))
    }

    /// The legend is also the totals table: naming a category without its figure
    /// makes the reader do arithmetic the screen already did.
    private func legend(_ breakdown: CostBreakdown) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(breakdown.presentCategories.enumerated()), id: \.offset) { index, category in
                if index > 0 { SekebunRule() }
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(tint(for: category, in: breakdown))
                        .frame(width: 9, height: 9)
                        .accessibilityHidden(true)
                    Text(category?.displayName ?? "Uncategorised")
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(category == nil ? .secondary : .primary)
                    Spacer(minLength: 8)
                    Text(SekebunFormatters.money(breakdown.total(for: category)))
                        .font(SekebunTypography.data)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// One crop hue at descending weights, in the order the categories appear.
    /// Uncategorised spend is drawn in ink rather than the crop colour, so a gap in
    /// the records never looks like a category the owner chose.
    private func tint(for category: CostCategory?, in breakdown: CostBreakdown) -> Color {
        guard let category else { return Color.primary.opacity(0.22) }
        let index = breakdown.presentCategories.firstIndex(of: category) ?? 0
        let steps = max(1, breakdown.presentCategories.count)
        let weight = 1.0 - (Double(index) / Double(steps)) * 0.68
        return context.tint.opacity(weight)
    }

    private func accessibilitySummary(_ breakdown: CostBreakdown) -> String {
        let byCategory = breakdown.presentCategories.map { category -> String in
            let name = category?.displayName ?? "Uncategorised"
            return "\(name) \(SekebunFormatters.moneyExact(breakdown.total(for: category)))"
        }
        return "Total \(SekebunFormatters.moneyExact(breakdown.total)) over "
            + "\(breakdown.months.count) months. "
            + byCategory.joined(separator: ", ") + "."
    }
}
