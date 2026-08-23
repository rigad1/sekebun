import SwiftUI

/// Twelve months by category: which months carry which trouble.
///
/// Intensity is a share of the busiest cell rather than an absolute count, so a
/// quiet farm's strip is still readable — and the caption says how many years are
/// folded together, because a heat strip that silently mixes three years into one
/// twelve-month row is a chart that lies by omission.
struct ObservationSeasonalityModule: View {
    let context: CropDashboardContext

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let monthInitials = ["J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"]

    private var seasonality: ObservationSeasonality {
        ObservationPresentation.seasonality(
            activities: context.activities,
            asOf: context.asOf
        )
    }

    var body: some View {
        let seasonality = self.seasonality
        if seasonality.isEmpty {
            DashboardEmptyState(
                title: "No categorised observations yet",
                message: ModuleCatalog.entry(for: .observationSeasonality)?.emptyState ?? "",
                systemImage: "square.grid.3x3"
            )
        } else {
            strip(seasonality)
        }
    }

    private func strip(_ seasonality: ObservationSeasonality) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Which months bring what?")
                    .font(SekebunTypography.rowTitle)
                Text(caption(seasonality))
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if dynamicTypeSize.isAccessibilitySize {
                // At accessibility sizes the grid becomes stacked rows: a 12-column
                // strip cannot survive the type scale, and the peak month is the
                // fact worth keeping.
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(seasonality.categories, id: \.self) { category in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(category.displayName)
                                .font(SekebunTypography.rowTitle)
                            Text(peakLine(seasonality, category: category))
                                .font(SekebunTypography.provenance)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } else {
                grid(seasonality)
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .contain)
    }

    private func grid(_ seasonality: ObservationSeasonality) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(seasonality.categories, id: \.self) { category in
                HStack(spacing: 3) {
                    Text(category.displayName)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                        .frame(width: 62, alignment: .leading)
                        .lineLimit(1)
                    ForEach(1...12, id: \.self) { month in
                        cell(seasonality, month: month, category: category)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(category.displayName)
                .accessibilityValue(peakLine(seasonality, category: category))
            }

            HStack(spacing: 3) {
                Spacer().frame(width: 62)
                ForEach(1...12, id: \.self) { month in
                    Text(Self.monthInitials[month - 1])
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func cell(
        _ seasonality: ObservationSeasonality,
        month: Int,
        category: ObservationCategory
    ) -> some View {
        let count = seasonality.count(month: month, category: category)
        let intensity = seasonality.intensity(month: month, category: category)
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(
                count == 0
                    ? SekebunVisualLanguage.surfaceSunken
                    : context.tint.opacity(0.18 + intensity * 0.72)
            )
            .frame(height: 20)
            .frame(maxWidth: .infinity)
            // Count as well as fill: intensity alone would make the strip a
            // colour-only encoding, which DESIGN.md does not allow.
            .overlay {
                if count > 1 {
                    Text("\(count)")
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(intensity > 0.55 ? Color.white : Color.primary)
                }
            }
    }

    private func caption(_ seasonality: ObservationSeasonality) -> String {
        let years = seasonality.yearsCovered
        let span = years <= 1 ? "one recorded year" : "\(years) recorded years"
        return "Confirmed observations by month, folded across \(span)"
    }

    private func peakLine(
        _ seasonality: ObservationSeasonality,
        category: ObservationCategory
    ) -> String {
        let counts = (1...12).map { ($0, seasonality.count(month: $0, category: category)) }
        let total = counts.reduce(0) { $0 + $1.1 }
        guard total > 0, let peak = counts.max(by: { $0.1 < $1.1 }), peak.1 > 0 else {
            return "None recorded"
        }
        let monthName = DateFormatter().monthSymbols?[peak.0 - 1] ?? "month \(peak.0)"
        return "\(total) recorded · busiest in \(monthName)"
    }
}
