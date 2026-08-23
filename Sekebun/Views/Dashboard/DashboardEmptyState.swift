import SwiftUI

/// What a module says before it has anything true to say.
///
/// Never "no data". A module with nothing yet is *waiting on a specific fact*, so it
/// names that fact and, where one exists, offers the action that supplies it. The
/// instruction is the module's own `emptyState` copy from the catalog, rendered
/// verbatim so the same module reads the same way wherever it is placed.
struct DashboardEmptyState: View {
    let title: String
    let message: String
    var systemImage: String = "circle.dashed"
    var action: (title: String, perform: () -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                    .accessibilityHidden(true)
                Text(title)
                    .font(SekebunTypography.rowTitle)
                Spacer(minLength: 0)
            }

            Text(message)
                .font(SekebunTypography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let action {
                Button(action: action.perform) {
                    SekebunChip(
                        title: action.title,
                        systemImage: "plus",
                        tint: SekebunVisualLanguage.accent,
                        filled: false
                    )
                }
                .buttonStyle(SekebunPressStyle())
                .frame(minHeight: SekebunVisualLanguage.minimumTapTarget, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(SekebunVisualLanguage.cardPadding)
        .sekebunPanel()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(message)")
    }
}
