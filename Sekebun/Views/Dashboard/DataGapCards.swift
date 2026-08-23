import SwiftUI

/// The questions the setup prompt could not answer.
///
/// Not a form and not an onboarding checklist — a short stack of cards that each
/// open normal capture. The dashboard below them is honest from minute one: modules
/// with data render, modules waiting on an answer show their instructive empty state,
/// and a card disappears the moment a confirmed record answers it.
struct DataGapCards: View {
    let crop: Crop
    let gaps: [DataGap]
    let onAnswer: (DataGap) -> Void

    var body: some View {
        if !gaps.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SekebunSectionLabel("Sekebun is asking", systemImage: "questionmark.circle") {
                    SekebunCountBadge(count: gaps.count, tint: SekebunVisualLanguage.accent)
                }
                .padding(.bottom, 8)

                ForEach(Array(gaps.enumerated()), id: \.element.id) { index, gap in
                    if index > 0 { SekebunRule() }
                    Button {
                        onAnswer(gap)
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(gap.question)
                                    .font(SekebunTypography.rowTitle)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("Answer by recording it")
                                    .font(SekebunTypography.provenance)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, 8)
                        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SekebunPressStyle())
                    .accessibilityHint("Opens capture so you can record the answer")
                }
            }
            .padding(SekebunVisualLanguage.cardPadding)
            .sekebunGlassCard()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("dashboard-data-gaps")
        }
    }
}
