import Charts
import SwiftUI

/// The owner opens this to decide when this crop performs and whether it is paying.
///
/// The screen answers that in words before it draws anything: a verdict sentence, the
/// one figure that backs it, then a receipt that keeps recorded money and committed
/// money apart. Charts sit below as the evidence for the sentence, and they are read by
/// touching them — scrubbing a month re-reads the verdict for that month, so the figure
/// and the chart are one instrument rather than two views of the same table.
///
/// That composition now lives in a **spec** rather than in this file: the screen is
/// `CropDashboardView` rendering modules from `ModuleCatalog`, which is what makes it
/// tunable later without the layout becoming whatever a prompt felt like.
struct CropDetailView: View {
    let crop: Crop

    var body: some View {
        // The confirmed spec if the owner has tuned this screen, the crop's template
        // if they have not. A crop without a spec is not unconfigured — it is on the
        // default, which is a composition someone designed.
        CropDashboardView(crop: crop, modules: DashboardSpecStore.modules(for: crop))
    }
}

// MARK: - Coffee and rice

/// Legacy crops are outside the live beta scope, so they keep the screen they already
/// had instead of being force-fit into a catalog built for palm and durian. When the
/// legacy enum cases go, this goes with them.
struct LegacyCropDetail: View {
    let context: CropDashboardContext

    private var crop: Crop { context.crop }
    private var ledgers: [CropMonthLedger] { context.ledgers }

    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 7) {
                SekebunSectionLabel("Season rhythm")
                SeasonBandView(cropType: crop.type, size: .medium)
            }
            .sekebunEntrance(1)

            VStack(alignment: .leading, spacing: 11) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("How is \(crop.type.displayName.lowercased()) paying?")
                        .font(SekebunTypography.rowTitle)
                    Text("Revenue vs field costs · IDR · latest 12 months")
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                }
                Chart {
                    ForEach(ledgers, id: \.month) { ledger in
                        BarMark(
                            x: .value("Month", ledger.month, unit: .month),
                            y: .value("Revenue", ledger.revenue)
                        )
                        .foregroundStyle(crop.type.accentColor)
                        BarMark(
                            x: .value("Month", ledger.month, unit: .month),
                            y: .value("Costs", -ledger.recordedCosts)
                        )
                        .foregroundStyle(Color.primary.opacity(0.32))
                    }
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
            }
            .padding(SekebunVisualLanguage.cardPadding)
            .sekebunPanel()
            .sekebunEntrance(2)

            VStack(alignment: .leading, spacing: 0) {
                SekebunSectionLabel("Operation").padding(.bottom, 7)
                if let area = crop.areaHa {
                    DetailFact(
                        label: "Area",
                        value: area.formatted(.number.precision(.fractionLength(1))) + " ha"
                    )
                }
                if let trees = crop.treeCount {
                    DetailFact(label: "Trees", value: trees.formatted())
                }
                if let harvest = crop.estimatedHarvestDate {
                    DetailFact(
                        label: "Estimated harvest",
                        value: SekebunFormatters.fullDate.string(from: harvest)
                    )
                }
                DetailFact(
                    label: "Evidence",
                    value: SekebunFormatters.freshness(
                        from: context.latestRecordDate,
                        relativeTo: context.asOf
                    )
                )
            }
            .sekebunEntrance(3)
        }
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
        .font(SekebunTypography.body)
        .padding(.vertical, 11)
        .overlay(alignment: .bottom) { SekebunRule() }
        .accessibilityElement(children: .combine)
    }
}
