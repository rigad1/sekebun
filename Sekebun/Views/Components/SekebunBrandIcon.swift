import SwiftUI

/// The shared Sekebun identity mark. Functional actions and navigation continue
/// to use SF Symbols; this view is reserved for places where the product itself
/// or its intelligence is being represented.
struct SekebunBrandIcon: View {
    let size: CGFloat

    init(size: CGFloat = 40) {
        self.size = size
    }

    var body: some View {
        Image("SekebunBrandIcon")
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.235, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }
}

#Preview("Brand icon") {
    HStack(spacing: 20) {
        SekebunBrandIcon(size: 56)
        SekebunBrandIcon(size: 32)
    }
    .padding()
}
