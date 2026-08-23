import SwiftUI

/// Liquid Glass belongs to the control layer only.
///
/// Building against the iOS 26 SDK already gives the navigation bar, tab bar, and
/// toolbar their system glass. This helper covers the few bespoke controls that
/// float above content, and degrades to a system material on older releases so the
/// same view code ships everywhere.
extension View {
    @ViewBuilder
    func sekebunGlass(
        in shape: some Shape,
        tint: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(sekebunGlassStyle(tint: tint, interactive: interactive), in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .overlay { shape.stroke(SekebunVisualLanguage.rule, lineWidth: 0.5) }
        }
    }

    /// Groups adjacent glass controls so the system can blend and morph them as one.
    @ViewBuilder
    func sekebunGlassGroup() -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer { self }
        } else {
            self
        }
    }
}

@available(iOS 26.0, *)
private func sekebunGlassStyle(tint: Color?, interactive: Bool) -> Glass {
    var glass = Glass.regular
    if let tint { glass = glass.tint(tint) }
    if interactive { glass = glass.interactive() }
    return glass
}
