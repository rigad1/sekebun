import SwiftUI

/// A deliberately wide type scale.
///
/// Density is not small text everywhere — it is *range*. Labels sit at 11pt and get
/// out of the way; numbers climb to 28pt and carry the screen. A scale that runs
/// 13→20pt makes everything compete and reads as bulky no matter how tight the
/// spacing is. These roles run 11→28pt so hierarchy does the work instead.
enum SekebunTypography {

    // MARK: - Recede (11pt)

    /// Section headers. Rendered uppercase and tracked by `SekebunSectionLabel`.
    static let sectionLabel = Font.caption2.weight(.semibold)

    /// Trust marks, freshness, counts, row context.
    static let provenance = Font.caption2

    /// Pills, chips, badges.
    static let chip = Font.caption2.weight(.semibold)

    // MARK: - Read (12–15pt)

    /// Inline quantities, equations, dates.
    static let data = Font.caption.monospacedDigit()

    /// Secondary copy.
    static let caption = Font.caption

    /// Supporting copy and chat text.
    static let body = Font.footnote

    /// Row titles — the densest thing that still has to be scannable.
    static let rowTitle = Font.subheadline.weight(.medium)

    /// A row title that heads its own group.
    static let rowTitleStrong = Font.subheadline.weight(.semibold)

    // MARK: - Lead (17–28pt)

    /// The one sentence a screen opens with.
    static let lead = Font.headline

    /// Screen and navigation titles.
    static let screenTitle = Font.title2.weight(.bold)

    /// Values inside a compact strip.
    static let metricCompact = Font.subheadline.weight(.semibold).monospacedDigit()

    /// Card and tile values.
    static let metric = Font.title3.weight(.semibold).monospacedDigit()

    /// The single number a screen is about. System rounded — the existing hero path,
    /// not a second type system.
    static let metricHero = Font.system(.title, design: .rounded).weight(.bold).monospacedDigit()
}
