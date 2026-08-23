import Foundation

/// One cell of the block board.
///
/// The owner thinks in squares, so the board draws squares — but the *fill* is the
/// fact, folded from confirmed records by `LandState`. Nothing here is a stored
/// status flag, and every figure leads back to the records that produced it.
struct BlockBoardCell: Identifiable, Equatable, Sendable {
    let blockID: UUID
    let label: String
    let state: LandState
    /// Money recorded against this block, all time.
    let costToDate: Int
    /// True when a land record landed inside the current fortnight — the block is
    /// being worked *now*, which the board marks the way the season strip does.
    let isActiveNow: Bool
    let latestRecordDate: Date?
    let recordCount: Int

    var id: UUID { blockID }

    var hasAnyRecord: Bool { recordCount > 0 }
}

/// The board as a whole, so the module can lead with one sentence before the grid.
struct BlockBoardSummary: Equatable, Sendable {
    let cells: [BlockBoardCell]
    let total: LandState
    /// Blocks with no land record at all — the gap the empty state asks about.
    let blocksAwaitingBaseline: [String]

    var isEmpty: Bool { cells.isEmpty }
    var hasAnyRecord: Bool { cells.contains(where: \.hasAnyRecord) }
}

@MainActor
enum BlockBoardPresentation {

    static let activeWindowDays = 14

    static func summary(
        blocks: [Block],
        activities: [Activity],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> BlockBoardSummary {
        let cells = blocks.map { block in
            cell(for: block, activities: activities, asOf: asOf, calendar: calendar)
        }
        return BlockBoardSummary(
            cells: cells,
            total: LandStateReducer.across(blocks: blocks, activities: activities, asOf: asOf),
            blocksAwaitingBaseline: cells.filter { !$0.hasAnyRecord }.map(\.label)
        )
    }

    static func cell(
        for block: Block,
        activities: [Activity],
        asOf: Date,
        calendar: Calendar = FarmAnalytics.localCalendar
    ) -> BlockBoardCell {
        let blockActivities = activities.filter { $0.blockID == block.id && $0.date <= asOf }
        let state = LandStateReducer.of(block: block, activities: activities, asOf: asOf)
        let cutoff = calendar.date(byAdding: .day, value: -activeWindowDays, to: asOf) ?? asOf

        return BlockBoardCell(
            blockID: block.id,
            label: block.label,
            state: state,
            costToDate: blockActivities.reduce(0) { $0 + FarmAnalytics.costValue(for: $1) },
            isActiveNow: blockActivities.contains {
                $0.activityType.measuresLandArea && $0.date >= cutoff
            },
            // Freshness is every record on the block, not only land work: a cost
            // recorded yesterday means the block is not stale even if no hectare moved.
            latestRecordDate: blockActivities.map(\.date).max(),
            recordCount: blockActivities.count
        )
    }

    /// The board's own line: `3.0 / 10 ha cleared · Rp12.4M`.
    static func detailLine(for cell: BlockBoardCell) -> String {
        guard cell.hasAnyRecord else { return "No land records yet" }
        let cleared = format(cell.state.clearedHa)
        let area = format(cell.state.areaHa)
        var line = "\(cleared) / \(area) ha cleared"
        if cell.state.replantedHa > 0 {
            line += " · \(format(cell.state.replantedHa)) replanted"
        }
        if cell.costToDate > 0 {
            line += " · " + SekebunFormatters.money(cell.costToDate)
        }
        return line
    }

    /// What a block with nothing recorded asks for, by name.
    static func emptyPrompt(for cell: BlockBoardCell) -> String {
        "No land records yet for Block \(cell.label) — say how much is cleared."
    }

    private static func format(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        let digits = rounded == rounded.rounded() ? 0 : 1
        return rounded.formatted(.number.precision(.fractionLength(digits)))
    }
}
