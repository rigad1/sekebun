import SwiftUI

struct CP0ReviewPreviewView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    sourceEvidence
                    reviewNotice
                    proposal
                    creationSummary
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 118)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Review proposal")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                confirmationBar
            }
        }
        .tint(.primary)
    }

    private var sourceEvidence: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Original evidence", systemImage: "photo.on.rectangle")
                    .font(.headline)
                Spacer()
                Text("Observed")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text("WhatsApp screenshot")
                    Text("·")
                    Text("Field Coordinator")
                    Spacer()
                    Text("17 Jul, 16:42")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Text("“Jual 1,2 ton TBS sawit harga Rp 2.400/kg kemarin”")
                    .font(.subheadline)
                    .textSelection(.enabled)

                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                    Text("Source stays attached to the saved activity")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var reviewNotice: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "wand.and.sparkles")
                .font(.subheadline.weight(.semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text("AI-suggested, you confirm")
                    .font(.subheadline.weight(.semibold))
                Text("Check inferred fields and add anything marked Needs input.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var proposal: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Oil palm sale")
                        .font(.headline)
                    Text("Proposal 1 of 1")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Label("High confidence", systemImage: "checkmark.circle")
                    .font(.caption.weight(.semibold))
            }
            .padding(.bottom, 10)

            ReviewField(label: "Destination", value: "Kebun Keluarga · Blok D & E", origin: "Inferred")
            Divider()
            ReviewField(label: "Activity", value: "Sell · 17 Jul 2026", origin: "Inferred")
            Divider()
            ReviewField(label: "Person", value: "Needs input", origin: nil, needsInput: true)
            Divider()
            ReviewField(label: "Quantity", value: "1,200 kg TBS", origin: "Observed")
            Divider()
            ReviewField(label: "Money", value: "Rp 2,400/kg · Rp 2,880,000", origin: "Observed")
            Divider()
            ReviewField(label: "Completion", value: "Completed", origin: "Inferred")
            Divider()
            ReviewField(label: "Risk / follow-up", value: "None identified", origin: "Inferred")
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var creationSummary: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "arrow.triangle.branch")
            VStack(alignment: .leading, spacing: 3) {
                Text("Will create 1 activity")
                    .font(.subheadline.weight(.semibold))
                Text("Adds Rp 2,880,000 to July sales · source attached")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var confirmationBar: some View {
        VStack(spacing: 8) {
            Divider()
            HStack(spacing: 12) {
                Button("Discard", role: .destructive, action: {})
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                    .frame(minWidth: 72, minHeight: 44)

                confirmButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .background(Color(uiColor: .systemBackground))
    }

    @ViewBuilder
    private var confirmButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: {}) {
                Label("Confirm activity", systemImage: "checkmark")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color(uiColor: .systemBackground))
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .tint(.primary)
        } else {
            Button(action: {}) {
                Label("Confirm activity", systemImage: "checkmark")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color(uiColor: .systemBackground))
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(.primary)
        }
    }
}

private struct ReviewField: View {
    let label: String
    let value: String
    let origin: String?
    var needsInput = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 86, alignment: .leading)

            Text(value)
                .font(.subheadline.monospacedDigit())
                .fontWeight(needsInput ? .semibold : .regular)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let origin {
                Text(origin)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if needsInput {
                Image(systemName: "exclamationmark.circle.fill")
                    .accessibilityLabel("Needs input")
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Double tap to edit")
    }
}

#Preview("Review · Light") {
    CP0ReviewPreviewView().preferredColorScheme(.light)
}

#Preview("Review · Dark") {
    CP0ReviewPreviewView().preferredColorScheme(.dark)
}
