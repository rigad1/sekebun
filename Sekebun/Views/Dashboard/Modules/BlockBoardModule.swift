import SwiftUI

/// The owner's "square thingy": one cell per block, and the fill is the fact.
///
/// Boards break the card cadence deliberately — the cells sit on `surfaceSunken`
/// inside one card, tiles on a surface rather than cards inside a card. State is
/// encoded as fill **plus** a written label, never colour alone, so the board reads
/// the same in greyscale and to a colour-blind owner.
struct BlockBoardModule: View {
    let context: CropDashboardContext
    /// Tapping a cell asks for that block's land baseline through normal capture.
    var onSelectBlock: (BlockBoardCell) -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var summary: BlockBoardSummary {
        BlockBoardPresentation.summary(
            blocks: context.blocks,
            activities: context.activities,
            asOf: context.asOf
        )
    }

    /// Accessibility sizes reflow the board to a single column; below that, two or
    /// three across depending on how many blocks there are.
    private var columnCount: Int {
        if dynamicTypeSize.isAccessibilitySize { return 1 }
        return summary.cells.count > 4 ? 3 : 2
    }

    var body: some View {
        if context.blocks.isEmpty {
            DashboardEmptyState(
                title: "No blocks yet",
                message: ModuleCatalog.entry(for: .blockBoard)?.emptyState ?? "",
                systemImage: "square.dashed"
            )
        } else {
            board(summary)
        }
    }

    private func board(_ summary: BlockBoardSummary) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Where does the land stand?")
                    .font(SekebunTypography.rowTitle)
                Text(headline(summary))
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 7),
                    count: columnCount
                ),
                spacing: 7
            ) {
                ForEach(summary.cells) { cell in
                    Button {
                        onSelectBlock(cell)
                    } label: {
                        BlockBoardCellView(cell: cell, tint: context.tint, asOf: context.asOf)
                    }
                    .buttonStyle(SekebunPressStyle())
                }
            }

            if summary.total.isOverReported {
                Label(
                    "Some blocks report more land than they have — the figures are capped at the block area.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(SekebunTypography.provenance)
                .foregroundStyle(SekebunVisualLanguage.signal)
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 11) {
                legend("Replanted", fill: context.tint)
                legend("Cleared", fill: context.tint.opacity(0.3))
                legend("Untouched", fill: SekebunVisualLanguage.surfaceSunken)
            }
            .font(SekebunTypography.provenance)
            .foregroundStyle(.secondary)
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Where does the land stand?")
    }

    private func headline(_ summary: BlockBoardSummary) -> String {
        guard summary.hasAnyRecord else {
            return "\(summary.cells.count) blocks · no land records yet"
        }
        let total = summary.total
        let cleared = fraction(total.clearedHa, of: total.areaHa)
        let replanted = total.replantedHa > 0
            ? " · \(fraction(total.replantedHa, of: total.areaHa)) replanted"
            : ""
        return "\(cleared) of \(summary.cells.count) blocks cleared" + replanted
    }

    private func fraction(_ value: Double, of total: Double) -> String {
        guard total > 0 else { return "0%" }
        return (value / total).formatted(.percent.precision(.fractionLength(0)))
    }

    private func legend(_ title: String, fill: Color) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(fill)
                .frame(width: 9, height: 9)
            Text(title)
        }
        .accessibilityHidden(true)
    }
}

/// One block. A square whose horizontal fill is the land state, with the numbers
/// written underneath — the shape gives the glance, the line gives the fact.
private struct BlockBoardCellView: View {
    let cell: BlockBoardCell
    let tint: Color
    let asOf: Date

    private static let barHeight: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(cell.label)
                    .font(SekebunTypography.rowTitleStrong)
                Text(areaLabel)
                    .font(SekebunTypography.data)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if cell.isActiveNow {
                    SekebunNowMark()
                }
            }

            GeometryReader { proxy in
                HStack(spacing: 0) {
                    segment(width: proxy.size.width * fraction(cell.state.replantedHa), fill: tint)
                    segment(
                        width: proxy.size.width * fraction(cell.state.clearedAwaitingHa),
                        fill: tint.opacity(0.3)
                    )
                    Spacer(minLength: 0)
                }
                .frame(height: Self.barHeight)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(SekebunVisualLanguage.surfaceSunken)
                )
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(SekebunVisualLanguage.rule, lineWidth: 0.5)
                }
            }
            .frame(height: Self.barHeight)

            Text(BlockBoardPresentation.detailLine(for: cell))
                .font(SekebunTypography.data)
                .foregroundStyle(cell.hasAnyRecord ? .secondary : .tertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(9)
        .frame(maxWidth: .infinity, minHeight: SekebunVisualLanguage.minimumTapTarget, alignment: .topLeading)
        .background(
            SekebunVisualLanguage.surfaceSunken.opacity(0.6),
            in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner, style: .continuous)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Block \(cell.label), \(areaLabel)")
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(
            cell.hasAnyRecord
                ? "Opens this block's land records"
                : "Records how much of this block is cleared"
        )
    }

    private func segment(width: CGFloat, fill: Color) -> some View {
        Rectangle()
            .fill(fill)
            .frame(width: max(0, width))
    }

    private func fraction(_ value: Double) -> Double {
        guard cell.state.areaHa > 0 else { return 0 }
        return min(1, max(0, value / cell.state.areaHa))
    }

    private var areaLabel: String {
        let rounded = (cell.state.areaHa * 10).rounded() / 10
        let digits = rounded == rounded.rounded() ? 0 : 1
        return rounded.formatted(.number.precision(.fractionLength(digits))) + " ha"
    }

    private var accessibilityValue: String {
        guard cell.hasAnyRecord else {
            return BlockBoardPresentation.emptyPrompt(for: cell)
        }
        return BlockBoardPresentation.detailLine(for: cell)
            + ". Last record " + SekebunFormatters.freshness(from: cell.latestRecordDate, relativeTo: asOf) + "."
    }
}

/// The breathing "now" treatment the season strip already uses, for a block being
/// worked this fortnight.
private struct SekebunNowMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBreathing = false

    var body: some View {
        Circle()
            .fill(SekebunVisualLanguage.accent)
            .frame(width: 6, height: 6)
            .opacity(isBreathing ? 0.45 : 1)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 1.4).repeatForever(autoreverses: true),
                value: isBreathing
            )
            .onAppear { isBreathing = !reduceMotion }
            .accessibilityHidden(true)
    }
}
