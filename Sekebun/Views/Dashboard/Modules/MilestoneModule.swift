import SwiftUI

/// A date that matters, and what has gone in before it arrives.
///
/// A strip, not an instrument: one horizontal run carrying a countdown, the
/// investment to date, and the trees actually standing. It tops out at `metric`,
/// never `metricHero` — the hero figure belongs to the verdict.
struct MilestoneModule: View {
    let context: CropDashboardContext

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var summary: MilestoneSummary {
        MilestonePresentation.summary(
            crop: context.crop,
            activities: context.activities,
            asOf: context.asOf
        )
    }

    var body: some View {
        let summary = self.summary
        if !summary.hasTarget && summary.investedToDate == 0 {
            DashboardEmptyState(
                title: "Nothing to count down to yet",
                message: ModuleCatalog.entry(for: .milestone)?.emptyState ?? "",
                systemImage: "calendar"
            )
        } else {
            strip(summary)
        }
    }

    private func strip(_ summary: MilestoneSummary) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text(summary.title)
                    .font(SekebunTypography.rowTitle)
                Text(MilestonePresentation.countdownLabel(summary, asOf: context.asOf))
                    .font(SekebunTypography.metric)
                    .foregroundStyle(summary.hasTarget ? .primary : .secondary)
            }

            if let progress = summary.progress,
               let firstRecord = summary.firstRecordDate,
               let target = summary.targetDate {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary).frame(height: 6)
                        Capsule()
                            .fill(context.tint.opacity(0.78))
                            .frame(width: proxy.size.width * progress, height: 6)
                        Circle()
                            .fill(context.tint)
                            .frame(width: 12, height: 12)
                            .offset(x: proxy.size.width * progress - 6)
                    }
                }
                .frame(height: 12)
                .accessibilityHidden(true)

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
                        detail: SekebunFormatters.day(target, relativeTo: context.asOf),
                        alignment: .trailing
                    )
                }
            } else if summary.hasTarget {
                Text("No field records yet, so there is nothing to measure progress from.")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            tiles(summary)
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func tiles(_ summary: MilestoneSummary) -> some View {
        let treeDetail = "\(summary.treesLost) lost · \(summary.treesReplaced) replaced"
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 7) {
                InvestmentTile(
                    label: "Invested to date",
                    money: summary.investedToDate,
                    detail: "Confirmed spend on this crop"
                )
                InvestmentTile(
                    label: "Trees standing",
                    value: summary.treesStanding.map { "\($0.formatted())" } ?? "Not recorded",
                    detail: treeDetail
                )
            }
        } else {
            HStack(spacing: 11) {
                InvestmentTile(
                    label: "Invested to date",
                    money: summary.investedToDate,
                    detail: "Confirmed spend on this crop"
                )
                InvestmentTile(
                    label: "Trees standing",
                    value: summary.treesStanding.map { "\($0.formatted())" } ?? "Not recorded",
                    detail: treeDetail
                )
            }
        }
    }
}
