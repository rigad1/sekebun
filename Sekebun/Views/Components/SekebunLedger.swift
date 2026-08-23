import SwiftUI

// The ledger vocabulary. Every screen composes from these so a record looks the
// same whether it is read on Today, in the Inbox, or inside a crop.

// MARK: - Section label

/// A ruled column header. Uppercase and tracked so it reads as a label rather than
/// competing with the content beneath it.
struct SekebunSectionLabel<Trailing: View>: View {
    let title: String
    var systemImage: String?
    var trailing: Trailing

    init(
        _ title: String,
        systemImage: String? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.systemImage = systemImage
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            Text(title.uppercased())
                .font(SekebunTypography.sectionLabel)
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            trailing
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

extension SekebunSectionLabel where Trailing == EmptyView {
    init(_ title: String, systemImage: String? = nil) {
        self.init(title, systemImage: systemImage) { EmptyView() }
    }
}

/// The count badge that sits at the end of a section label.
struct SekebunCountBadge: View {
    let count: Int
    var tint: Color = SekebunVisualLanguage.accent

    var body: some View {
        Text(count, format: .number)
            .font(SekebunTypography.provenance.monospacedDigit())
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(tint.opacity(0.14), in: Capsule())
            .accessibilityLabel("\(count) items")
    }
}

// MARK: - Glyph well

/// A record's kind, shown as a symbol in a tinted well.
struct SekebunGlyphWell: View {
    let systemImage: String
    var tint: Color = SekebunVisualLanguage.accent
    var wash: Color?
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                wash ?? tint.opacity(0.13),
                in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Provenance

/// The trust mark. Provenance is repeated as a compact mark, never as a sentence.
struct SekebunProvenanceMark: View {
    let text: String
    var isStale = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isStale ? "clock" : "checkmark.seal.fill")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(isStale ? Color.secondary : SekebunVisualLanguage.accent)
            Text(text)
                .font(SekebunTypography.provenance.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isStale ? "Evidence \(text) old" : "Confirmed, \(text)")
    }
}

// MARK: - Ledger row

/// One line of the ledger: what kind, what happened, how much, how fresh.
struct SekebunLedgerRow: View {
    let systemImage: String
    let title: String
    var subtitle: String?
    var amount: String?
    var provenance: String?
    var tint: Color = .secondary
    var showsChevron = false
    var amountIsSignal = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 22)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(SekebunTypography.rowTitle)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                if let amount {
                    Text(amount)
                        .font(SekebunTypography.data.weight(.semibold))
                        .foregroundStyle(amountIsSignal ? SekebunVisualLanguage.signal : .primary)
                }
                if let provenance {
                    SekebunProvenanceMark(text: provenance)
                }
            }

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 7)
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Stat tile

/// A labelled number. Used for the pulse strip and every KPI grid.
struct SekebunStatTile: View {
    let label: String
    var value: String = ""
    /// When set, the value renders as money with its currency mark subordinated.
    var money: Int?
    var detail: String?
    var valueTint: Color = .primary
    var showsPositiveSign = false
    var alignment: HorizontalAlignment = .leading
    /// Three-up strips need a smaller value than a two-up KPI grid; money strings
    /// are long enough that title3 truncates rather than scales at this width.
    var isCompact = false

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(label.uppercased())
                .font(SekebunTypography.provenance)
                .tracking(0.5)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Group {
                if let money {
                    SekebunMoneyText(
                        amount: money,
                        font: isCompact ? SekebunTypography.metricCompact : SekebunTypography.metric,
                        markFont: SekebunTypography.provenance,
                        tint: valueTint,
                        showsPositiveSign: showsPositiveSign
                    )
                } else {
                    Text(value)
                        .font(isCompact ? SekebunTypography.metricCompact : SekebunTypography.metric)
                        .foregroundStyle(valueTint)
                        .contentTransition(.numericText())
                }
            }
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            if let detail {
                Text(detail)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, isCompact ? 8 : 0)
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .center)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(label): \(money.map(SekebunFormatters.moneyExact) ?? value)"
        )
    }
}

// MARK: - Chip

/// A small stateful label: stage, status, or the DEMO marker.
struct SekebunChip: View {
    let title: String
    var systemImage: String?
    var tint: Color = .secondary
    var filled = true

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(title)
                .font(SekebunTypography.chip)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background {
            if filled {
                Capsule().fill(tint.opacity(0.13))
            } else {
                Capsule().strokeBorder(tint.opacity(0.45), lineWidth: 1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

// MARK: - Hairline

/// The one separator, inset to the content it divides.
struct SekebunRule: View {
    var leadingInset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(SekebunVisualLanguage.rule)
            .frame(height: 0.5)
            .padding(.leading, leadingInset)
            .accessibilityHidden(true)
    }
}

// MARK: - Press feedback

/// The single press response for custom tappable surfaces.
///
/// A spring rather than an ease: a card that settles reads as a physical object, and
/// the difference between the two is most of what "responsive" means in the hand.
/// Bounce stays at zero — this is weight, not personality.
struct SekebunPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(
                reduceMotion ? nil : .spring(duration: 0.28, bounce: 0),
                value: configuration.isPressed
            )
    }
}
