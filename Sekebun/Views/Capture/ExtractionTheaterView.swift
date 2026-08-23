import SwiftUI

/// One truthful status for real pending work. This deliberately contains no
/// inferred fields, staged progress, scan, shimmer, or minimum display time.
struct TruthfulExtractionStatusView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let sourceKind: EvidenceKind

    var body: some View {
        ZStack {
            Color.black.opacity(reduceTransparency ? 0.42 : 0.28)
                .ignoresSafeArea()

            HStack(spacing: 14) {
                if reduceMotion {
                    Image(systemName: sourceKind.systemImage)
                        .font(SekebunTypography.metric)
                        .foregroundStyle(SekebunVisualLanguage.accent)
                } else {
                    ProgressView()
                        .tint(SekebunVisualLanguage.accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(sourceKind.statusTitle)
                        .font(SekebunTypography.rowTitle)
                    Text("Your original evidence is already saved.")
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .frame(maxWidth: 360, alignment: .leading)
            .background {
                if reduceTransparency {
                    RoundedRectangle(cornerRadius: SekebunVisualLanguage.sheetCorner, style: .continuous)
                        .fill(Color(uiColor: .secondarySystemGroupedBackground))
                } else {
                    RoundedRectangle(cornerRadius: SekebunVisualLanguage.sheetCorner, style: .continuous)
                        .fill(.regularMaterial)
                }
            }
            .padding(20)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sourceKind.statusTitle) Your original evidence is already saved.")
        .accessibilityIdentifier("extraction-processing-status")
    }
}

private extension EvidenceKind {
    var statusTitle: String {
        switch self {
        case .text: "Reading field update…"
        case .image: "Reading photo…"
        case .screenshot: "Reading screenshot…"
        case .receipt: "Reading receipt…"
        }
    }

    var systemImage: String {
        switch self {
        case .text: "text.quote"
        case .image, .screenshot: "photo"
        case .receipt: "receipt"
        }
    }
}
