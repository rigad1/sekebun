import SwiftUI

/// The first-run choice between synthetic demo fixtures and a clean owner store.
///
/// Shown exactly once, before any seeding happens, and never again unless the app
/// is reinstalled: the choice persists in `@AppStorage` (see `StoreMode`) rather than
/// being inferred from the store's contents. Choosing demo seeds the same fixtures
/// the app has always shipped, visibly labelled. Choosing owner starts empty and
/// routes into the promptable farm creation flow that already shipped as CP-E —
/// this screen adds no onboarding of its own.
struct StoreModeChoiceView: View {
    let onChoose: (StoreMode) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                VStack(alignment: .leading, spacing: 8) {
                    SekebunBrandIcon(size: 56)
                    Text("Welcome to Sekebun")
                        .font(SekebunTypography.screenTitle)
                    Text("Choose how to start. Owner mode cannot switch back to demo without reinstalling the app.")
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 12)

                choiceCard(
                    title: "Explore the demo",
                    detail: "A fictional oil palm and durian farm with synthetic evidence, records, and history. Labelled as demo everywhere it appears.",
                    systemImage: "sparkles",
                    identifier: "store-mode-demo"
                ) { onChoose(.demo) }

                choiceCard(
                    title: "Run my own farm",
                    detail: "Starts empty. You describe your farm in your own words; Sekebun proposes the structure and you confirm it before anything is created.",
                    systemImage: "leaf",
                    identifier: "store-mode-owner"
                ) { onChoose(.owner) }

                Text("Nothing is created or seeded until you choose.")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.vertical, 24)
        }
        .background(SekebunVisualLanguage.canvas)
    }

    @ViewBuilder
    private func choiceCard(
        title: String,
        detail: String,
        systemImage: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(SekebunVisualLanguage.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(SekebunTypography.rowTitleStrong)
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(SekebunVisualLanguage.cardPadding)
            .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
            .sekebunPanel()
            .contentShape(Rectangle())
        }
        .buttonStyle(SekebunPressStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }
}

/// Owner mode's landing page before any farm exists.
///
/// Rather than the generic "select a farm" empty state the demo tabs fall back to,
/// an owner with zero farms is routed straight into the CP-E promptable farm
/// creation flow (`AddFarmFlow`) — no new onboarding is built here, only the door
/// into the one that already shipped.
struct OwnerEmptyStateView: View {
    let onAddFarm: () -> Void

    var body: some View {
        VStack(spacing: SekebunVisualLanguage.sectionGap) {
            Spacer(minLength: 0)

            SekebunBrandIcon(size: 56)

            VStack(spacing: 6) {
                Text("Set up your farm")
                    .font(SekebunTypography.lead)
                Text("Describe your farm in your own words. Sekebun proposes the structure; nothing is created until you confirm it.")
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 360)
            }

            Button(action: onAddFarm) {
                Label("Describe your farm", systemImage: "text.badge.plus")
                    .font(SekebunTypography.rowTitleStrong)
                    .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
                    .padding(.horizontal, 20)
            }
            .buttonStyle(.borderedProminent)
            .tint(SekebunVisualLanguage.accent)
            .accessibilityIdentifier("owner-empty-state-add-farm")

            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SekebunVisualLanguage.screenInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Store mode choice") {
    StoreModeChoiceView(onChoose: { _ in })
}

#Preview("Owner empty state") {
    NavigationStack {
        OwnerEmptyStateView(onAddFarm: {})
    }
}
