import SwiftUI

/// The next decisions for this crop, each with the reason behind it.
///
/// Dense rows on a solid surface, hairline-ruled — glass belongs to the leading
/// surfaces, not to a list you scan. Every row is the same sentence Today shows for
/// the same item, because both read `AttentionPresentation`: the farm never appears
/// to report two different things.
struct AttentionModule: View {
    let context: CropDashboardContext
    var onOpen: ((AttentionAction) -> Void)?

    private var actions: [AttentionAction] { context.actions }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SekebunSectionLabel("Needs attention", systemImage: "circle.dashed") {
                if !actions.isEmpty {
                    SekebunCountBadge(
                        count: actions.count,
                        tint: actions.contains(where: \.isUrgent)
                            ? SekebunVisualLanguage.signal
                            : SekebunVisualLanguage.accent
                    )
                }
            }
            .padding(.bottom, actions.isEmpty ? 4 : 8)

            if actions.isEmpty {
                Text(ModuleCatalog.entry(for: .attention)?.emptyState ?? "")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                    if index > 0 { SekebunRule(leadingInset: 34) }
                    AttentionModuleRow(action: action)
                        .contentShape(Rectangle())
                        .onTapGesture { onOpen?(action) }
                }
            }
        }
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .contain)
    }
}

private struct AttentionModuleRow: View {
    let action: AttentionAction

    var body: some View {
        HStack(spacing: 10) {
            SekebunGlyphWell(
                systemImage: action.symbolName,
                tint: action.isUrgent ? SekebunVisualLanguage.signal : .secondary,
                wash: action.isUrgent
                    ? SekebunVisualLanguage.signalWash
                    : Color.primary.opacity(0.06),
                size: 26
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(action.rowTitle)
                    .font(SekebunTypography.rowTitle)
                    .lineLimit(1)
                Text(action.context)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
        }
        .padding(.vertical, 7)
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(action.title). \(action.context)")
    }
}
