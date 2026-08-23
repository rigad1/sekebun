import SwiftUI

/// Palm's actual rhythm, from records.
///
/// Palm is cut on a repeating round rather than by calendar month, so the question an
/// owner asks is "when was the last round, and is the next one late?" — not "which
/// fortnight of the year is it?" Every tick here is a confirmed harvest.
struct HarvestRoundsModule: View {
    let context: CropDashboardContext

    private var cadence: HarvestCadence { context.cadence }
    private var tint: Color { context.tint }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            SekebunSectionLabel("Harvest rounds")

            if cadence.rounds.count < 2 {
                Text(ModuleCatalog.entry(for: .harvestRounds)?.emptyState ?? "")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text(summary)
                    .font(SekebunTypography.rowTitle)
                    .foregroundStyle(cadence.isOverdue ? SekebunVisualLanguage.signal : .primary)
                    .fixedSize(horizontal: false, vertical: true)

                tickStrip

                HStack {
                    Text(SekebunFormatters.day(cadence.rounds.first!.date, relativeTo: context.asOf))
                    Spacer()
                    Text(SekebunFormatters.day(cadence.rounds.last!.date, relativeTo: context.asOf))
                }
                .font(SekebunTypography.provenance.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Harvest rounds")
        .accessibilityValue(accessibilitySummary)
    }

    private var tickStrip: some View {
        let heaviest = max(cadence.heaviestRound?.kilograms ?? 1, 1)
        return HStack(alignment: .bottom, spacing: 4) {
            ForEach(cadence.rounds) { round in
                Capsule(style: .continuous)
                    .fill(tint.opacity(round.id == cadence.rounds.last?.id ? 0.95 : 0.42))
                    .frame(height: max(6, 34 * round.kilograms / heaviest))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 34, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private var summary: String {
        var parts: [String] = []
        if let since = cadence.daysSinceLastRound {
            parts.append(since == 0 ? "Last round today" : "Last round \(since)d ago")
        }
        if let gap = cadence.typicalGapDays {
            parts.append("usual gap \(gap)d")
        }
        let line = parts.joined(separator: " · ")
        return cadence.isOverdue ? line + " — next round is late" : line
    }

    private var accessibilitySummary: String {
        guard cadence.rounds.count >= 2 else {
            return "Fewer than two harvest rounds recorded."
        }
        let total = cadence.rounds.map(\.kilograms).reduce(0, +)
        return "\(cadence.rounds.count) recorded rounds totalling "
            + SekebunFormatters.weight(kilograms: total) + ". " + summary + "."
    }
}
