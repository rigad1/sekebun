import SwiftUI

enum SeasonBandSize {
    case mini
    case medium

    var trackHeight: CGFloat { self == .mini ? 14 : 28 }
    var showsMonths: Bool { self == .medium }
}

struct SeasonBandView: View {
    let cropType: CropType
    var size: SeasonBandSize = .medium
    var referenceDate: Date = CP1Fixtures.asOfDate
    var showsNowLabel = false
    var isPulsing = false

    private var definition: CropSeasonDefinition { .definition(for: cropType) }

    var body: some View {
        VStack(spacing: size == .mini ? 0 : 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        ForEach(1...12, id: \.self) { month in
                            monthTrack(month)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Rectangle()
                        .fill(.primary)
                        .frame(width: 2, height: size.trackHeight + 8)
                        .offset(x: markerOffset(totalWidth: proxy.size.width) - 1)
                        .accessibilityHidden(true)

                    if size == .medium {
                        Circle()
                            .fill(.primary)
                            .frame(width: 6, height: 6)
                            .offset(x: markerOffset(totalWidth: proxy.size.width) - 3, y: -3)
                            .accessibilityHidden(true)
                    }

                    if showsNowLabel {
                        Text("Now")
                            .font(.system(size: 8, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                            .fixedSize()
                            .padding(.horizontal, 2)
                            .background(Color(uiColor: .secondarySystemBackground))
                            .offset(
                                x: nowLabelOffset(totalWidth: proxy.size.width),
                                y: -2
                            )
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: size.trackHeight + 8)
                .drawingGroup()
                .accessibilityHidden(true)
            }
            .frame(height: size.trackHeight + 8)

            if size.showsMonths {
                HStack(spacing: 0) {
                    ForEach(Array(Calendar.current.veryShortMonthSymbols.enumerated()), id: \.offset) { _, month in
                        Text(month)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(cropType.displayName) season")
        .accessibilityValue("\(cropType.currentSeasonLabel). \(definition.accessibilitySummary)")
        .scaleEffect(isPulsing ? 1.018 : 1)
        .brightness(isPulsing ? 0.10 : 0)
        .shadow(color: cropType.accentColor.opacity(isPulsing ? 0.34 : 0), radius: 7)
    }

    @ViewBuilder
    private func monthTrack(_ month: Int) -> some View {
        let phase = definition.phase(in: month)
        if cropType == .sawit {
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule().fill(cropType.accentColor.opacity(0.82))
                }
            }
            .frame(height: phase == .primary ? 8 : 6)
        } else {
            Capsule(style: .continuous)
                .fill(fill(for: phase))
                .frame(height: height(for: phase))
        }
    }

    private func fill(for phase: SeasonPhase) -> Color {
        switch phase {
        case .primary: cropType.accentColor.opacity(0.88)
        case .secondary: cropType.accentColor.opacity(0.30)
        case .quiet: Color.primary.opacity(0.09)
        }
    }

    private func height(for phase: SeasonPhase) -> CGFloat {
        switch (size, phase) {
        case (.mini, .primary): 10
        case (.mini, .secondary): 6
        case (.mini, .quiet): 4
        case (.medium, .primary): 18
        case (.medium, .secondary): 11
        case (.medium, .quiet): 6
        }
    }

    private func markerOffset(totalWidth: CGFloat) -> CGFloat {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        let month = calendar.component(.month, from: referenceDate)
        let day = calendar.component(.day, from: referenceDate)
        let dayCount = calendar.range(of: .day, in: .month, for: referenceDate)?.count ?? 30
        return totalWidth * ((Double(month - 1) + Double(day - 1) / Double(dayCount)) / 12)
    }

    private func nowLabelOffset(totalWidth: CGFloat) -> CGFloat {
        min(max(markerOffset(totalWidth: totalWidth) - 11, 0), max(0, totalWidth - 22))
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
        .font(.caption2)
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
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(crop.type.accentColor)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(crop.name)
                            .font(.caption.weight(.semibold))
                        SeasonBandView(cropType: crop.type, size: .mini)
                    }
                }
            }
        }
    }
}
