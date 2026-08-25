import SwiftData
import SwiftUI

/// The output view: what each crop is worth, how its month is going, where it sits in
/// its year, and the one thing it needs next.
///
/// Each crop gets a full card rather than a summary line — with only two crops, thin
/// rows leave most of the screen empty while the questions an owner actually asks
/// ("what did it earn this month?", "when does it fruit?") stay a tap away.
struct KebunView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Farm.createdAt) private var allFarms: [Farm]
    @Query(sort: \Crop.createdAt) private var allCrops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var allActivities: [Activity]
    @Namespace private var cropNavigation

    let activeFarmID: UUID?
    let onRecord: (CapturePrefill) -> Void

    init(activeFarmID: UUID?, onRecord: @escaping (CapturePrefill) -> Void = { _ in }) {
        self.activeFarmID = activeFarmID
        self.onRecord = onRecord
        _allFarms = Query(
            filter: FarmRouting.farmPredicate(activeFarmID: activeFarmID),
            sort: \Farm.createdAt
        )
        _allCrops = Query(
            filter: FarmRouting.cropPredicate(activeFarmID: activeFarmID),
            sort: \Crop.createdAt
        )
        _allActivities = Query(
            filter: FarmRouting.activityPredicate(activeFarmID: activeFarmID),
            sort: \Activity.date,
            order: .reverse
        )
    }

    private var farm: Farm? { FarmRouting.farm(activeFarmID: activeFarmID, from: allFarms) }
    private var crops: [Crop] { FarmRouting.crops(activeFarmID: activeFarmID, from: allCrops) }
    private var activities: [Activity] {
        FarmRouting.activities(activeFarmID: activeFarmID, from: allActivities, crops: allCrops)
    }
    private var attentionActions: [AttentionAction] {
        AttentionPresentation.actions(
            items: RulesEngine.needsAttention(activities: activities, crops: crops, asOf: DemoClock.asOf),
            activities: activities,
            asOf: DemoClock.asOf
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if farm != nil {
                    ForEach(Array(crops.enumerated()), id: \.element.id) { index, crop in
                        CropCard(
                            crop: crop,
                            activities: activities.filter { $0.cropID == crop.id },
                            next: AttentionPresentation.next(for: crop.id, in: attentionActions),
                            namespace: cropNavigation,
                            reduceMotion: reduceMotion,
                            onRecord: { onRecord(recordPrefill(for: crop)) }
                        )
                        .sekebunEntrance(index)
                        .sekebunScrollDepth()
                    }
                } else {
                    ContentUnavailableView(
                        "Select a farm",
                        systemImage: "square.stack.3d.up.slash",
                        description: Text("Choose a farm from the menu above to see its crops.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 420)
                }
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.top, 4)
            .padding(.bottom, ShellChromeMetrics.barLift(isCompact: false) + 24)
        }
        .sekebunChromeScroll()
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Farm")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Recording from a crop card carries that crop into capture, which the global
    /// button cannot know. Review still has the final say on the destination.
    private func recordPrefill(for crop: Crop) -> CapturePrefill {
        CapturePrefill(
            cropID: crop.id,
            cropName: crop.name,
            activityType: crop.type == .sawit ? .harvest : .observation,
            suggestedText: ""
        )
    }
}

// MARK: - Crop card

private struct CropCard: View {
    let crop: Crop
    let activities: [Activity]
    let next: AttentionAction?
    let namespace: Namespace.ID
    let reduceMotion: Bool
    let onRecord: () -> Void

    private var hero: CropHeroStat { CropHeroStat(crop: crop, activities: activities) }
    private var month: CropMonthStats { CropMonthStats(crop: crop, activities: activities) }
    private var latestEvidence: Date? { activities.map(\.date).max() }

    var body: some View {
        VStack(spacing: 0) {
            NavigationLink {
                CropDetailView(crop: crop)
                    .cropDetailTransition(id: crop.id, in: namespace, reduceMotion: reduceMotion)
            } label: {
                cardBody
                    .cropCardTransition(id: crop.id, in: namespace, reduceMotion: reduceMotion)
            }
            .buttonStyle(SekebunPressStyle())
            .accessibilityHint("Opens \(crop.name) details")
            .accessibilityIdentifier("crop-card-\(crop.type.rawValue)")

            footer
        }
        .padding(11)
        .sekebunPanel()
    }

    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                SekebunGlyphWell(
                    systemImage: crop.type.symbolName,
                    tint: crop.type.accentColor,
                    wash: crop.type.accentWash,
                    size: 32
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(crop.name)
                        .font(SekebunTypography.rowTitleStrong)
                        .foregroundStyle(.primary)
                    Text(crop.displayBlockLabel)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                SekebunChip(title: crop.currentStage.displayName, tint: crop.type.accentColor)
            }

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    if let money = hero.money {
                        SekebunMoneyText(
                            amount: money,
                            font: SekebunTypography.metricHero,
                            markFont: SekebunTypography.body
                        )
                    } else {
                        Text(hero.value)
                            .font(SekebunTypography.metricHero)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    Text(hero.label)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                CropSparkline(points: hero.trend, tint: crop.type.accentColor)
                    .frame(width: 88, height: 34)
            }

            // The month, which is the question a card can answer that a row cannot.
            HStack(spacing: 0) {
                ForEach(month.stats) { stat in
                    if stat.id != month.stats.first?.id {
                        Rectangle()
                            .fill(SekebunVisualLanguage.rule)
                            .frame(width: 0.5, height: 26)
                            .accessibilityHidden(true)
                    }
                    SekebunStatTile(
                        label: stat.label,
                        value: stat.value,
                        money: stat.money,
                        isCompact: true
                    )
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 2)
            .background(
                SekebunVisualLanguage.surfaceSunken.opacity(0.55),
                in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner, style: .continuous)
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(crop.type.currentSeasonLabel)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    SekebunProvenanceMark(
                        text: SekebunFormatters.freshness(from: latestEvidence, relativeTo: DemoClock.asOf),
                        isStale: next?.symbolName == "clock"
                    )
                }
                SeasonBandView(cropType: crop.type, size: .mini, referenceDate: DemoClock.asOf)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(crop.name), \(crop.displayBlockLabel). \(crop.currentStage.displayName). "
                + "\(hero.label): \(hero.value). "
                + "Next: \(next?.title ?? "nothing outstanding")."
        )
    }

    /// The next decision and a way to answer it, side by side. Recording from here is
    /// the one input verb the output screens keep, because it carries crop context the
    /// global capture button cannot.
    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: next?.symbolName ?? "checkmark.seal.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(next == nil ? SekebunVisualLanguage.accent : .secondary)
                .frame(width: 16)
                .accessibilityHidden(true)
            Text(next?.rowTitle ?? "Nothing outstanding")
                .font(SekebunTypography.provenance.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button(action: onRecord) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                    Text("Record")
                }
                .font(SekebunTypography.chip)
                .foregroundStyle(SekebunVisualLanguage.accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(SekebunVisualLanguage.accentWash, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(SekebunPressStyle())
            .accessibilityLabel("Record for \(crop.name)")
            .accessibilityIdentifier("crop-record-\(crop.type.rawValue)")
        }
        .padding(.top, 10)
        .overlay(alignment: .top) { SekebunRule() }
    }
}

/// A twelve-month shape, not a decoration: the same net series the crop's money chart
/// plots, so the card and the detail agree.
private struct CropSparkline: View {
    let points: [Int]
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let values = points.isEmpty ? [0] : points
            let minimum = Double(values.min() ?? 0)
            let maximum = Double(values.max() ?? 0)
            let span = max(maximum - minimum, 1)
            let step = values.count > 1 ? proxy.size.width / Double(values.count - 1) : proxy.size.width

            Path { path in
                for (index, value) in values.enumerated() {
                    let x = Double(index) * step
                    let y = proxy.size.height * (1 - (Double(value) - minimum) / span)
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(tint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))

            if let last = values.last {
                let y = proxy.size.height * (1 - (Double(last) - minimum) / span)
                Circle()
                    .fill(tint)
                    .frame(width: 4, height: 4)
                    .position(x: proxy.size.width, y: y)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Card statistics

private struct CropCardStat: Identifiable {
    let id: String
    let label: String
    var value: String = ""
    var money: Int?
}

/// The three figures that answer "how is this month going" for each crop.
///
/// Palm is a producing block, so it reports money and weight. Durian is still an
/// investment, so it reports what has gone in and when a return is expected — the same
/// card shape asking each crop the question that actually applies to it.
@MainActor
private struct CropMonthStats {
    let stats: [CropCardStat]

    init(crop: Crop, activities: [Activity]) {
        let calendar = FarmAnalytics.localCalendar
        let currentMonth = activities.filter {
            calendar.isDate($0.date, equalTo: DemoClock.asOf, toGranularity: .month)
        }
        // Fall back to the latest month with records rather than reporting zeroes to
        // anyone who opens the app before this month's first entry.
        let reference: [Activity]
        if currentMonth.isEmpty, let latest = activities.map(\.date).max() {
            reference = activities.filter { calendar.isDate($0.date, equalTo: latest, toGranularity: .month) }
        } else {
            reference = currentMonth
        }

        let revenue = reference.reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) }
        let costs = reference.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
        let harvested = reference.reduce(0.0) { partial, activity in
            guard activity.activityType == .harvest, activity.unit?.lowercased() == "kg" else {
                return partial
            }
            return partial + (activity.quantity ?? 0)
        }

        switch crop.type {
        case .sawit, .kopi, .padi:
            stats = [
                CropCardStat(id: "revenue", label: "Revenue", money: revenue),
                CropCardStat(
                    id: "harvest",
                    label: "Harvest",
                    value: SekebunFormatters.weight(kilograms: harvested)
                ),
                CropCardStat(id: "costs", label: "Costs", money: costs)
            ]
        case .durian:
            stats = [
                CropCardStat(id: "trees", label: "Trees", value: crop.treeCount.map(String.init) ?? "—"),
                CropCardStat(id: "spend", label: "Spend", money: costs),
                CropCardStat(
                    id: "fruit",
                    label: "First fruit",
                    value: crop.estimatedHarvestDate
                        .map { "~\(calendar.component(.year, from: $0) + 1)" } ?? "—"
                )
            ]
        }
    }
}

@MainActor
private struct CropHeroStat {
    let value: String
    /// Set when the hero figure is money, so the card can subordinate the currency mark.
    let money: Int?
    let label: String
    let trend: [Int]

    init(crop: Crop, activities: [Activity]) {
        let performance = FarmAnalytics.monthlyPerformance(
            for: crop.id,
            activities: activities,
            through: DemoClock.asOf,
            monthCount: 12
        )
        trend = performance.map(\.net)

        let calendar = FarmAnalytics.localCalendar
        let year = calendar.component(.year, from: DemoClock.asOf)
        let thisYear = activities.filter { calendar.component(.year, from: $0.date) == year }
        let revenue = thisYear.reduce(0) { $0 + FarmAnalytics.revenueValue(for: $1) }
        let harvested = thisYear.reduce(0.0) { partial, activity in
            guard activity.activityType == .harvest, activity.unit?.lowercased() == "kg" else {
                return partial
            }
            return partial + (activity.quantity ?? 0)
        }

        if revenue > 0 {
            value = SekebunFormatters.money(revenue)
            money = revenue
            label = "revenue · \(year)"
        } else if harvested > 0 {
            value = SekebunFormatters.weight(kilograms: harvested)
            money = nil
            label = "harvested · \(year)"
        } else {
            let invested = thisYear.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) }
            value = SekebunFormatters.money(invested)
            money = invested
            label = "invested · \(year)"
        }
    }
}

private extension View {
    @ViewBuilder
    func cropCardTransition(id: UUID, in namespace: Namespace.ID, reduceMotion: Bool) -> some View {
        if reduceMotion { self } else { self.matchedTransitionSource(id: id, in: namespace) }
    }

    @ViewBuilder
    func cropDetailTransition(id: UUID, in namespace: Namespace.ID, reduceMotion: Bool) -> some View {
        if reduceMotion { self } else { self.navigationTransition(.zoom(sourceID: id, in: namespace)) }
    }
}
