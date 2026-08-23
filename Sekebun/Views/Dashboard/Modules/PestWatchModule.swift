import SwiftUI

/// What is wrong, what was done about it, and what it cost.
///
/// Dense rows on a solid surface — glass belongs to the leading surfaces. Resolved
/// items fold away rather than disappearing: an observation that was checked again
/// is still evidence, just not a decision.
struct PestWatchModule: View {
    let context: CropDashboardContext
    var onSelectObservation: ((UUID) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsResolved = false

    private var watch: PestWatch {
        ObservationPresentation.pestWatch(
            activities: context.activities,
            blocks: context.blocks,
            asOf: context.asOf
        )
    }

    var body: some View {
        let watch = self.watch
        if watch.isEmpty {
            DashboardEmptyState(
                title: "Nothing on the watchlist",
                message: ModuleCatalog.entry(for: .pestWatch)?.emptyState ?? "",
                systemImage: "eye"
            )
        } else {
            list(watch)
        }
    }

    private func list(_ watch: PestWatch) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SekebunSectionLabel("Pest & disease watch") {
                if !watch.open.isEmpty {
                    SekebunCountBadge(count: watch.open.count, tint: SekebunVisualLanguage.signal)
                }
            }
            .padding(.bottom, 8)

            if watch.open.isEmpty {
                Text("Every observation has been checked again.")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 4)
            } else {
                ForEach(Array(watch.open.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { SekebunRule(leadingInset: 34) }
                    PestWatchRow(item: item, asOf: context.asOf)
                        .contentShape(Rectangle())
                        .onTapGesture { onSelectObservation?(item.observationID) }
                }
            }

            if !watch.resolved.isEmpty {
                SekebunRule()
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.21)) {
                        showsResolved.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(showsResolved ? "Hide resolved" : "\(watch.resolved.count) resolved")
                        Image(systemName: showsResolved ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(SekebunTypography.provenance.weight(.semibold))
                    .foregroundStyle(SekebunVisualLanguage.accent)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showsResolved {
                    ForEach(watch.resolved) { item in
                        SekebunRule(leadingInset: 34)
                        PestWatchRow(item: item, asOf: context.asOf)
                            .opacity(0.68)
                    }
                }
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .contain)
    }
}

private struct PestWatchRow: View {
    let item: PestWatchItem
    let asOf: Date

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            SekebunGlyphWell(
                systemImage: item.category == .pest ? "ant" : "cross.case",
                tint: item.isResolved ? .secondary : SekebunVisualLanguage.signal,
                wash: item.isResolved
                    ? Color.primary.opacity(0.06)
                    : SekebunVisualLanguage.signalWash,
                size: 26
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.category.displayName)
                        .font(SekebunTypography.rowTitle)
                    Spacer(minLength: 4)
                    Text(ageLabel)
                        .font(SekebunTypography.data)
                        .foregroundStyle(.secondary)
                }
                if let notes = item.notes {
                    Text(notes)
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(followUpLine)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(item.hasTreatment ? SekebunVisualLanguage.accent : .secondary)
            }
        }
        .padding(.vertical, 7)
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.category.displayName) observation, \(ageLabel)")
        .accessibilityValue([item.notes, followUpLine].compactMap { $0 }.joined(separator: ". "))
    }

    /// A treatment is stated by the record that links to it — never assembled from
    /// two things that happened to sit near each other in time.
    private var followUpLine: String {
        var parts: [String] = []
        if let blockLabel = item.blockLabel { parts.append("Block \(blockLabel)") }
        if item.hasTreatment {
            let cost = item.treatmentCost > 0
                ? " · " + SekebunFormatters.money(item.treatmentCost)
                : ""
            parts.append("Treated\(cost)")
        } else {
            parts.append("No treatment recorded")
        }
        if let resolvedOn = item.resolvedOn {
            parts.append("checked again " + SekebunFormatters.day(resolvedOn, relativeTo: asOf))
        }
        return parts.joined(separator: " · ")
    }

    private var ageLabel: String {
        item.daysSince == 0 ? "today" : "\(item.daysSince)d"
    }
}
