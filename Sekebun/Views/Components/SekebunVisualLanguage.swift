import SwiftUI
import UIKit

/*
 THESIS: An instrument panel for one farm — dense, precise, and calm. Every screen
 opens on information, not on chrome.
 COLOR: One green with one meaning. Only urgency and crop identity earn a hue.
 MATERIAL: Liquid Glass carries the floating layer — navigation, the tab bar, and the
 primary surfaces that sit above the canvas. Dense record lists stay on solid tone so
 small type keeps its contrast.
 DEPTH: A half-point rule and a specular glass edge. Never a drop shadow.
*/
enum SekebunVisualLanguage {

    // MARK: - Identity

    /// Sekebun, confirmation, positive money, selected navigation. The only green.
    static let accent = adaptive(
        light: UIColor(red: 0.020, green: 0.549, blue: 0.231, alpha: 1),
        dark: UIColor(red: 0.180, green: 0.820, blue: 0.400, alpha: 1)
    )

    static let accentDeep = adaptive(
        light: UIColor(red: 0.012, green: 0.380, blue: 0.165, alpha: 1),
        dark: UIColor(red: 0.039, green: 0.380, blue: 0.180, alpha: 1)
    )

    static let accentWash = adaptive(
        light: UIColor(red: 0.020, green: 0.549, blue: 0.231, alpha: 0.10),
        dark: UIColor(red: 0.180, green: 0.820, blue: 0.400, alpha: 0.14)
    )

    // MARK: - Signal

    /// Unpaid money and overdue action. Nothing else.
    static let signal = adaptive(
        light: UIColor(red: 0.816, green: 0.204, blue: 0.173, alpha: 1),
        dark: UIColor(red: 0.949, green: 0.384, blue: 0.341, alpha: 1)
    )

    static let signalWash = adaptive(
        light: UIColor(red: 0.816, green: 0.204, blue: 0.173, alpha: 0.10),
        dark: UIColor(red: 0.949, green: 0.384, blue: 0.341, alpha: 0.14)
    )

    // MARK: - Crop identity

    /// Durian identity only — never a status.
    static let durian = adaptive(
        light: UIColor(red: 0.710, green: 0.478, blue: 0.118, alpha: 1),
        dark: UIColor(red: 0.878, green: 0.639, blue: 0.243, alpha: 1)
    )

    static let durianWash = adaptive(
        light: UIColor(red: 0.710, green: 0.478, blue: 0.118, alpha: 0.12),
        dark: UIColor(red: 0.878, green: 0.639, blue: 0.243, alpha: 0.16)
    )

    // MARK: - Money series

    /// Money in. Same green as identity — revenue is the brand colour earning its keep.
    static let inflow = accent
    /// Money out. Amber, never slate-blue and never a second green.
    static let outflow = adaptive(
        light: UIColor(red: 0.890, green: 0.557, blue: 0.196, alpha: 1),
        dark: UIColor(red: 0.960, green: 0.655, blue: 0.290, alpha: 1)
    )
    /// The month under the finger on a cashflow chart. Blue is selection, not a series.
    static let monthSelection = adaptive(
        light: UIColor(red: 0.180, green: 0.478, blue: 0.910, alpha: 1),
        dark: UIColor(red: 0.353, green: 0.616, blue: 0.980, alpha: 1)
    )
    /// Warm inner glow on the detached Record circle.
    static let recordGlow = adaptive(
        light: UIColor(red: 0.910, green: 0.365, blue: 0.255, alpha: 0.55),
        dark: UIColor(red: 0.960, green: 0.420, blue: 0.290, alpha: 0.62)
    )

    // MARK: - Surfaces

    /// Opaque near-navy in dark mode so glass chrome can pick up colour from content.
    /// Light mode keeps the system grouped canvas.
    static let canvas = adaptive(
        light: .systemGroupedBackground,
        dark: UIColor(red: 0.000, green: 0.031, blue: 0.078, alpha: 1) // #000814
    )
    /// Dense record lists, a step lighter than the canvas.
    static let surface = adaptive(
        light: .secondarySystemGroupedBackground,
        dark: UIColor(red: 0.051, green: 0.086, blue: 0.145, alpha: 1)
    )
    /// Tiles nested inside a surface.
    static let surfaceSunken = adaptive(
        light: .tertiarySystemGroupedBackground,
        dark: UIColor(red: 0.078, green: 0.118, blue: 0.184, alpha: 1)
    )
    /// Every hairline.
    static let rule = Color(uiColor: .separator).opacity(0.55)

    // MARK: - Shape

    static let elementCorner: CGFloat = 9
    static let cardCorner: CGFloat = 15
    static let sheetCorner: CGFloat = 22

    // MARK: - Spacing

    /// Tight enough that content reaches the edges, wide enough to breathe.
    static let screenInset: CGFloat = 14
    static let sectionGap: CGFloat = 17
    static let cardPadding: CGFloat = 11
    static let minimumTapTarget: CGFloat = 44

    // MARK: - Construction

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

// MARK: - Surfaces

/// A primary surface: Liquid Glass over the canvas.
///
/// Over a plain dark ground, glass reads as a faintly luminous panel with a specular
/// edge — the panel looks lit rather than drawn, which is exactly the iOS 26 idiom.
/// It is reserved for surfaces that lead a screen; long record lists use `sekebunPanel`
/// so their 11–13pt type keeps full contrast.
struct SekebunGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .sekebunGlass(
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                interactive: false
            )
            // The glass layer is drawn behind the content and does not itself take
            // touches, so a card used as a navigation label would only be tappable
            // where its text happens to be. The shape restores the whole surface.
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// A solid surface for dense content.
struct SekebunPanelModifier: ViewModifier {
    var cornerRadius: CGFloat
    var fill: Color

    func body(content: Content) -> some View {
        content
            .background(fill, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(SekebunVisualLanguage.rule, lineWidth: 0.5)
            }
    }
}

extension View {
    /// The leading surface on a screen.
    func sekebunGlassCard(cornerRadius: CGFloat = SekebunVisualLanguage.cardCorner) -> some View {
        modifier(SekebunGlassCardModifier(cornerRadius: cornerRadius))
    }

    /// A solid surface for dense lists and nested content.
    func sekebunPanel(
        cornerRadius: CGFloat = SekebunVisualLanguage.cardCorner,
        fill: Color = SekebunVisualLanguage.surface
    ) -> some View {
        modifier(SekebunPanelModifier(cornerRadius: cornerRadius, fill: fill))
    }

    /// Transitional alias; resolves to the solid panel.
    func sekebunCard(
        cornerRadius: CGFloat = SekebunVisualLanguage.cardCorner,
        fill: Color = SekebunVisualLanguage.surface
    ) -> some View {
        sekebunPanel(cornerRadius: cornerRadius, fill: fill)
    }
}
