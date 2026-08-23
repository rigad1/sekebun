import Charts
import SwiftUI

/// Actual against plan, over the program's horizon.
///
/// The actuals come from the same `LandState` fold the block board reads, so this
/// module and the board beside it can never disagree about how much land moved.
struct ProgramProgressModule: View {
    let context: CropDashboardContext

    private var program: Program? {
        ProgramPresentation.activeProgram(for: context.crop, asOf: context.asOf)
    }

    var body: some View {
        if let program {
            let progress = ProgramPresentation.progress(
                program: program,
                blocks: context.blocks,
                activities: context.activities,
                asOf: context.asOf
            )
            if progress.isEmpty {
                emptyState
            } else {
                chart(progress)
            }
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        DashboardEmptyState(
            title: "No program set",
            message: ModuleCatalog.entry(for: .programProgress)?.emptyState ?? "",
            systemImage: "calendar.badge.clock"
        )
    }

    private func chart(_ progress: ProgramProgress) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text(progress.name)
                    .font(SekebunTypography.rowTitle)
                Text(headline(progress))
                    .font(SekebunTypography.metric)
                    .foregroundStyle(progress.isBehind ? SekebunVisualLanguage.signal : .primary)
            }

            Chart {
                ForEach(progress.periods) { period in
                    BarMark(
                        x: .value("Period", period.periodStart, unit: .year),
                        y: .value("Target", period.target)
                    )
                    .foregroundStyle(Color.primary.opacity(0.16))

                    BarMark(
                        x: .value("Period", period.periodStart, unit: .year),
                        y: .value("Actual", period.actual),
                        width: .ratio(0.42)
                    )
                    .foregroundStyle(context.tint.opacity(0.9))
                }
            }
            .chartLegend(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .year)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.year())
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let hectares = value.as(Double.self) {
                            Text(hectares.formatted(.number.precision(.fractionLength(0))) + " ha")
                        }
                    }
                }
            }
            .frame(height: 156)

            Text("Solid bars are confirmed records; the pale bar behind each is the plan.")
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(progress.name)
        .accessibilityValue(accessibilitySummary(progress))
    }

    /// Reads against the whole program, not against what is due so far: on day one
    /// of a four-year plan nothing is due yet, and "0 of 0 ha" is not a fact.
    private func headline(_ progress: ProgramProgress) -> String {
        let actual = progress.cumulativeActual.formatted(.number.precision(.fractionLength(0...1)))
        let target = progress.totalTarget.formatted(.number.precision(.fractionLength(0...1)))
        let verb = progress.metric.displayName.lowercased()
        return "\(actual) of \(target) ha \(verb) · \(progress.paceLabel.lowercased())"
    }

    private func accessibilitySummary(_ progress: ProgramProgress) -> String {
        let periods = progress.periods.map { period in
            "\(period.actual.formatted(.number.precision(.fractionLength(0...1)))) hectares "
                + "against \(period.target.formatted(.number.precision(.fractionLength(0...1))))"
        }
        return "\(progress.metric.displayName). " + progress.paceLabel + ". "
            + periods.joined(separator: ". ") + "."
    }
}

/// Producing income against program spend, period by period.
///
/// The claim "the old trees fund the clearing" is either true in the records or it
/// is not, and this is where it is settled.
struct CashflowBridgeModule: View {
    let context: CropDashboardContext

    private var program: Program? {
        ProgramPresentation.activeProgram(for: context.crop, asOf: context.asOf)
    }

    var body: some View {
        if let program {
            let bridge = ProgramPresentation.cashflowBridge(
                program: program,
                activities: context.activities,
                asOf: context.asOf
            )
            if bridge.isEmpty {
                emptyState
            } else {
                chart(bridge)
            }
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        DashboardEmptyState(
            title: "Nothing to bridge yet",
            message: ModuleCatalog.entry(for: .cashflowBridge)?.emptyState ?? "",
            systemImage: "arrow.left.arrow.right"
        )
    }

    private func chart(_ bridge: CashflowBridge) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Does production fund the program?")
                    .font(SekebunTypography.rowTitle)
                Text(headline(bridge))
                    .font(SekebunTypography.metric)
                    .foregroundStyle(
                        (bridge.coverage ?? 1) >= 1 ? .primary : SekebunVisualLanguage.signal
                    )
            }

            Chart {
                ForEach(bridge.periods) { period in
                    BarMark(
                        x: .value("Period", period.periodStart, unit: .year),
                        y: .value("Income", period.income)
                    )
                    .foregroundStyle(SekebunVisualLanguage.accent.opacity(0.85))

                    BarMark(
                        x: .value("Period", period.periodStart, unit: .year),
                        y: .value("Program spend", -period.programSpend)
                    )
                    .foregroundStyle(Color.primary.opacity(0.32))
                }
            }
            .chartLegend(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .year)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.year())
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
            .frame(height: 156)

            Text("Income is confirmed sales on this crop; spend is money recorded against clearing and planting.")
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Does production fund the program?")
        .accessibilityValue(accessibilitySummary(bridge))
    }

    private func headline(_ bridge: CashflowBridge) -> String {
        guard let coverage = bridge.coverage else {
            return SekebunFormatters.money(bridge.totalIncome) + " in · nothing spent yet"
        }
        let percent = coverage.formatted(.percent.precision(.fractionLength(0)))
        return percent + " of program spend covered"
    }

    private func accessibilitySummary(_ bridge: CashflowBridge) -> String {
        "Income \(SekebunFormatters.moneyExact(bridge.totalIncome)) against program spend "
            + "\(SekebunFormatters.moneyExact(bridge.totalProgramSpend)) over "
            + "\(bridge.periods.count) periods."
    }
}
