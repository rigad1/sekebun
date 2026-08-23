import SwiftUI

enum SeasonBandSize {
    case mini
    case medium

    var trackHeight: CGFloat { self == .mini ? 8 : 18 }
    var showsMonths: Bool { self == .medium }
}

/// Where a crop sits in its year.
///
/// Palm and durian need different instruments. Durian has real seasons, so it gets a
/// twelve-month phase band. Palm harvests on a roughly fortnightly cadence all year —
/// drawing that as a solid green bar says nothing, so palm instead gets a strip of
/// harvest cycles with the current one lit and the rest reading as past or upcoming.
struct SeasonBandView: View {
    let cropType: CropType
    var size: SeasonBandSize = .medium
    var referenceDate: Date = CP1Fixtures.asOfDate
    var showsNowLabel = false
    var isPulsing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nowOpacity: Double = 1

    private var definition: CropSeasonDefinition { .definition(for: cropType) }

    var body: some View {
        Group {
            if cropType == .sawit {
                cycleStrip
            } else {
                phaseBand
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(cropType.displayName) season")
        .accessibilityValue("\(cropType.currentSeasonLabel). \(definition.accessibilitySummary)")
        .brightness(isPulsing ? 0.10 : 0)
        .animation(.easeOut(duration: 0.32), value: isPulsing)
    }

    // MARK: - Palm: harvest cycles

    private var cycleStrip: some View {
        let index = currentCycleIndex
        return HStack(spacing: 2) {
            ForEach(0..<Self.cycleCount, id: \.self) { cycle in
                Capsule(style: .continuous)
                    .fill(cycleFill(cycle, current: index))
                    .frame(height: cycle == index ? size.trackHeight : size.trackHeight * 0.62)
                    .frame(maxWidth: .infinity)
                    .opacity(cycle == index ? nowOpacity : 1)
            }
        }
        .frame(height: size.trackHeight)
        .onAppear {
            // Palm is harvested on a repeating cadence, so the current cycle is a live
            // position rather than a static highlight. A slow breath says "now" the way
            // a cursor does; it stops entirely under Reduce Motion.
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                nowOpacity = 0.55
            }
        }
    }

    private func cycleFill(_ cycle: Int, current: Int) -> Color {
        if cycle == current { return cropType.accentColor }
        if cycle < current { return cropType.accentColor.opacity(0.42) }
        return cropType.accentColor.opacity(0.16)
    }

    /// Palm is harvested on a repeating cadence rather than by calendar month, so the
    /// strip counts completed cycles since the start of the year.
    private var currentCycleIndex: Int {
        let calendar = Self.localCalendar
        let day = calendar.ordinality(of: .day, in: .year, for: referenceDate) ?? 1
        return min(Self.cycleCount - 1, max(0, (day - 1) / Self.cycleLengthDays))
    }

    private static let cycleLengthDays = 14
    private static let cycleCount = 26

    // MARK: - Durian and others: month phases

    private var phaseBand: some View {
        VStack(spacing: size == .mini ? 0 : 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        ForEach(1...12, id: \.self) { month in
                            Capsule(style: .continuous)
                                .fill(fill(for: definition.phase(in: month)))
                                .frame(height: height(for: definition.phase(in: month)))
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Rectangle()
                        .fill(.primary.opacity(0.7))
                        .frame(width: 1.5, height: size.trackHeight + 6)
                        .offset(x: markerOffset(totalWidth: proxy.size.width))
                        .accessibilityHidden(true)

                    if showsNowLabel {
                        Text("Now")
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                            .fixedSize()
                            .offset(x: nowLabelOffset(totalWidth: proxy.size.width), y: -14)
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: size.trackHeight + 6)
            }
            .frame(height: size.trackHeight + 6)

            if size.showsMonths {
                HStack(spacing: 0) {
                    ForEach(Array(Calendar.current.veryShortMonthSymbols.enumerated()), id: \.offset) { _, month in
                        Text(month)
                            .font(SekebunTypography.provenance.monospaced())
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func fill(for phase: SeasonPhase) -> Color {
        switch phase {
        case .primary: cropType.accentColor.opacity(0.88)
        case .secondary: cropType.accentColor.opacity(0.34)
        case .quiet: Color.primary.opacity(0.08)
        }
    }

    private func height(for phase: SeasonPhase) -> CGFloat {
        switch (size, phase) {
        case (.mini, .primary): 8
        case (.mini, .secondary): 6
        case (.mini, .quiet): 4
        case (.medium, .primary): 18
        case (.medium, .secondary): 12
        case (.medium, .quiet): 7
        }
    }

    private func markerOffset(totalWidth: CGFloat) -> CGFloat {
        let calendar = Self.localCalendar
        let month = calendar.component(.month, from: referenceDate)
        let day = calendar.component(.day, from: referenceDate)
        let dayCount = calendar.range(of: .day, in: .month, for: referenceDate)?.count ?? 30
        return totalWidth * ((Double(month - 1) + Double(day - 1) / Double(dayCount)) / 12)
    }

    private func nowLabelOffset(totalWidth: CGFloat) -> CGFloat {
        min(max(markerOffset(totalWidth: totalWidth) - 11, 0), max(0, totalWidth - 26))
    }

    private static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        return calendar
    }
}

extension CropType {
    var currentSeasonLabel: String {
        switch self {
        case .sawit: "Harvest · next cycle 11d"
        case .durian: "Flowering"
        case .kopi: "Peak harvest"
        case .padi: "Growing · harvest Sep"
        }
    }
}

struct SeasonBandLegend: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 9) {
                LegendItem(mark: .harvest, label: "harvest")
                LegendItem(mark: .growth, label: "flowering/growing")
                LegendItem(mark: .offSeason, label: "off-season")
            }
            VStack(alignment: .leading, spacing: 2) {
                LegendItem(mark: .harvest, label: "harvest")
                LegendItem(mark: .growth, label: "flowering/growing")
                LegendItem(mark: .offSeason, label: "off-season")
            }
        }
        .font(SekebunTypography.provenance)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Season legend: harvest, flowering or growing, and off-season")
    }
}

private struct LegendItem: View {
    let mark: SeasonLegendMark
    let label: String

    var body: some View {
        HStack(spacing: 2) {
            markView.frame(width: 10, height: 12)
            Text(label)
        }
        .fixedSize()
    }

    @ViewBuilder
    private var markView: some View {
        switch mark {
        case .harvest:
            Capsule().fill(Color.primary.opacity(0.72)).frame(width: 3, height: 12)
        case .growth:
            RoundedRectangle(cornerRadius: 1).fill(Color.primary.opacity(0.52)).frame(width: 6, height: 6)
        case .offSeason:
            Circle().fill(Color.primary.opacity(0.26)).frame(width: 3, height: 3)
        }
    }
}

private enum SeasonLegendMark {
    case harvest
    case growth
    case offSeason
}

private enum SeasonPhase {
    case primary
    case secondary
    case quiet
}

private struct CropSeasonDefinition {
    let primary: Set<Int>
    let secondary: Set<Int>
    let accessibilitySummary: String

    func phase(in month: Int) -> SeasonPhase {
        if primary.contains(month) { return .primary }
        if secondary.contains(month) { return .secondary }
        return .quiet
    }

    static func definition(for crop: CropType) -> Self {
        switch crop {
        case .kopi:
            .init(
                primary: [6, 7, 8], secondary: [4, 5, 9],
                accessibilitySummary: "Flowering and ripening April to May; main harvest June to August."
            )
        case .padi:
            .init(
                primary: [3, 4, 9, 10], secondary: [1, 2, 7, 8],
                accessibilitySummary: "Two cycles: planting January and July; harvest March to April and September to October."
            )
        case .sawit:
            .init(
                primary: Set(1...12), secondary: [],
                accessibilitySummary: "Continuous harvest cadence every ten to fourteen days throughout the year."
            )
        case .durian:
            .init(
                primary: [11, 12, 1], secondary: [8, 9, 10, 2],
                accessibilitySummary: "Flowering August to September, fruiting October, harvest November to January."
            )
        }
    }
}

struct AllCropSeasonBandsView: View {
    let crops: [Crop]

    var body: some View {
        VStack(spacing: 14) {
            ForEach(crops) { crop in
                HStack(spacing: 11) {
                    Image(systemName: crop.type.symbolName)
                        .font(SekebunTypography.caption.weight(.semibold))
                        .foregroundStyle(crop.type.accentColor)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(crop.name)
                            .font(SekebunTypography.caption.weight(.semibold))
                        SeasonBandView(cropType: crop.type, size: .mini)
                    }
                }
            }
        }
    }
}
