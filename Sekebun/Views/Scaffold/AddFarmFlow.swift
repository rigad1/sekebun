import SwiftData
import SwiftUI

/// "Add farm" is a conversation, not a form.
///
/// One free-text field and three chips that prefill an example. What the owner types
/// compiles into a proposal; the proposal is reviewed exactly the way an extraction
/// proposal is reviewed; only Confirm creates anything.
struct AddFarmFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Handed the new farm's ID so the shell can switch to it.
    var onCreated: (UUID) -> Void = { _ in }

    @State private var proposal: FarmScaffoldProposal?

    var body: some View {
        ZStack {
            if let proposal {
                NavigationStack {
                    FarmScaffoldReviewView(
                        proposal: proposal,
                        onBack: { self.proposal = nil },
                        onCreated: { farmID in
                            onCreated(farmID)
                            dismiss()
                        }
                    )
                }
                .transition(.opacity)
            } else {
                NavigationStack {
                    AddFarmPromptView(onCompile: { self.proposal = $0 })
                }
                .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? .easeOut(duration: 0.14) : .snappy(duration: 0.32, extraBounce: 0),
            value: proposal?.prompt
        )
    }
}

/// The prompt field. Voice is the keyboard's, not ours.
private struct AddFarmPromptView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool

    let onCompile: (FarmScaffoldProposal) -> Void

    @State private var prompt = ""

    private var canCompile: Bool {
        prompt.trimmingCharacters(in: .whitespacesAndNewlines).count >= 12
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Describe the farm")
                        .font(SekebunTypography.lead)
                    Text("Crop, size, blocks, and what's happening now. Sekebun proposes the structure; you confirm it.")
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                TextField(
                    "For example: oil palm, 50 hectares in 5 blocks of 10 ha, we're clearing now.",
                    text: $prompt,
                    axis: .vertical
                )
                .font(SekebunTypography.body)
                .lineLimit(5...12)
                .focused($isFocused)
                .padding(SekebunVisualLanguage.cardPadding)
                .sekebunPanel()
                .accessibilityIdentifier("add-farm-prompt")

                VStack(alignment: .leading, spacing: 7) {
                    SekebunSectionLabel("Start from")
                    ForEach(FarmScaffoldCompiler.templates) { template in
                        Button {
                            prompt = template.prompt
                            isFocused = true
                        } label: {
                            HStack(spacing: 8) {
                                Text(template.title)
                                    .font(SekebunTypography.rowTitle)
                                    .foregroundStyle(.primary)
                                Spacer(minLength: 8)
                                Image(systemName: "text.append")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(SekebunVisualLanguage.accent)
                            }
                            .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
                            .padding(.horizontal, SekebunVisualLanguage.cardPadding)
                            .sekebunPanel()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SekebunPressStyle())
                        .accessibilityHint("Fills the description with an example you can edit")
                    }
                }

                Text("Nothing is created until you review and confirm the proposal.")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.vertical, 12)
        }
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Add farm")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Read it") {
                    onCompile(FarmScaffoldCompiler.compile(prompt: prompt, asOf: DemoClock.asOf))
                }
                .disabled(!canCompile)
                .accessibilityIdentifier("add-farm-compile")
            }
        }
    }
}
