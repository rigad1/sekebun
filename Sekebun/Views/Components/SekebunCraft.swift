import SwiftUI

/*
 The craft layer.

 Sekebun's owner is far from his farm and depends on other people's messages. The arc
 the app exists to serve is uncertainty → evidence → confirmation → trust, so motion
 here is spent almost entirely on that arc: the moment a secondhand claim becomes a
 fact he owns. Everything else stays still.

 Three rules hold this together:
   1. Motion explains a change. If nothing changed, nothing moves.
   2. Haptics have a vocabulary, not a volume. Each feel means one thing.
   3. Reduce Motion is a different design, not a disabled one — the information still
      arrives, it simply arrives at once.
*/

// MARK: - Money

/// Money with the currency mark optically subordinated.
///
/// `Rp126M` set in one weight makes the reader parse two characters of currency before
/// reaching the number that matters. Dropping the mark to ~70% and to secondary ink
/// lets the figure land first, which is the whole job of a metric.
struct SekebunMoneyText: View {
    let amount: Int
    var font: Font = SekebunTypography.metric
    var markFont: Font = SekebunTypography.data
    var tint: Color = .primary
    var showsPositiveSign = false

    var body: some View {
        (
            Text(prefix)
                .font(markFont)
                .foregroundStyle(tint.opacity(0.55))
            + Text(figure)
                .font(font)
                .foregroundStyle(tint)
        )
        .monospacedDigit()
        .contentTransition(.numericText())
        .accessibilityLabel(SekebunFormatters.moneyExact(amount))
    }

    /// Splits `−Rp4.3M` into its mark (`−Rp`) and its figure (`4.3M`).
    private var parts: (mark: String, figure: String) {
        let rendered = SekebunFormatters.money(amount)
        guard let range = rendered.range(of: "Rp") else { return ("", rendered) }
        return (String(rendered[..<range.upperBound]), String(rendered[range.upperBound...]))
    }

    private var prefix: String {
        showsPositiveSign && amount > 0 ? "+" + parts.mark : parts.mark
    }

    private var figure: String { parts.figure }
}

// MARK: - Entrance

/// A staggered arrival for a screen's sections.
///
/// One orchestrated page load reads as more considered than a dozen scattered
/// micro-animations, and it costs nothing at rest. The delay is small enough that the
/// screen still feels instant — it just resolves rather than snapping.
struct SekebunEntrance: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasArrived = false

    func body(content: Content) -> some View {
        content
            .opacity(hasArrived ? 1 : 0)
            .offset(y: hasArrived ? 0 : 12)
            .onAppear {
                guard !reduceMotion else {
                    hasArrived = true
                    return
                }
                withAnimation(.smooth(duration: 0.44).delay(Double(index) * 0.05)) {
                    hasArrived = true
                }
            }
    }
}

/// Depth at the scroll edges: content recedes slightly as it leaves, so the screen
/// reads as a stack of surfaces rather than a flat list that clips.
struct SekebunScrollDepth: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.62)
                    .scaleEffect(phase.isIdentity ? 1 : 0.975)
            }
        }
    }
}

extension View {
    /// Marks a section's place in the screen's arrival order.
    func sekebunEntrance(_ index: Int) -> some View {
        modifier(SekebunEntrance(index: index))
    }

    /// Applies the shared scroll-edge depth.
    func sekebunScrollDepth() -> some View {
        modifier(SekebunScrollDepth())
    }
}

// MARK: - The confirmation stamp

/// The app's signature moment.
///
/// Confirming a proposal is the instant a message from someone else becomes a record
/// the owner owns, so it is the one place that gets a deliberate, physical gesture: a
/// seal that presses on rather than fading in. Everything about it is short — a stamp
/// that lingers would undercut the confidence it is meant to convey.
struct SekebunSeal: View {
    var size: CGFloat = 34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(SekebunVisualLanguage.accent)
            .scaleEffect(isPressed ? 1 : 1.45)
            .opacity(isPressed ? 1 : 0)
            .rotationEffect(.degrees(isPressed ? 0 : -14))
            .onAppear {
                guard !reduceMotion else {
                    isPressed = true
                    return
                }
                withAnimation(.spring(duration: 0.34, bounce: 0.22)) {
                    isPressed = true
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Haptic vocabulary

/// One feel per meaning, so the hand learns the app.
///
/// Scattering `.selection` across every tap teaches nothing; the point of haptics is
/// that a confirmation and a scrub tick should never feel the same.
enum SekebunHaptic {
    /// A record was committed to the ledger.
    static let confirmed = SensoryFeedback.success
    /// A value passed a detent — a month crossed while scrubbing a chart.
    static let detent = SensoryFeedback.selection
    /// A surface opened or closed.
    static let disclosure = SensoryFeedback.impact(weight: .light, intensity: 0.7)
    /// Something could not be read or saved.
    static let refused = SensoryFeedback.error
}
