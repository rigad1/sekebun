import SwiftData
import SwiftUI
import UIKit

struct ReviewProposalView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Farm.name) private var farms: [Farm]
    @Query(sort: \Crop.name) private var crops: [Crop]
    @Bindable var draft: ExtractionDraft
    var onConfirmed: ((Activity) -> Void)?
    @State private var errorMessage: String?
    @State private var didConfirm = false

    var body: some View {
        Form {
            sourceSection
            Section {
                Label(draft.modelUsed == "deterministic-demo" ? "Demo suggestion, you confirm" : "AI-suggested, you confirm", systemImage: "sparkles")
                    .font(.headline)
                Text("Observed values come from the source. Destination and normalized dates may be inferred.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Proposal") {
                Picker("Farm · Inferred", selection: $draft.proposedFarmID) {
                    Text("Needs input").tag(UUID?.none)
                    ForEach(farms) { Text($0.name).tag(Optional($0.id)) }
                }
                Picker("Crop · Inferred", selection: $draft.proposedCropID) {
                    Text("Farm general").tag(UUID?.none)
                    ForEach(crops.sorted { $0.type.presentationOrder < $1.type.presentationOrder }) {
                        Text("\($0.name) · \($0.displayBlockLabel)").tag(Optional($0.id))
                    }
                }
                Picker("Activity · Inferred", selection: $draft.proposedActivityType) {
                    Text("Needs input").tag(ActivityType?.none)
                    ForEach(ActivityType.allCases, id: \.self) { Text(label($0)).tag(Optional($0)) }
                }
                DatePicker("Date · Inferred", selection: dateBinding, displayedComponents: .date)
                TextField("Quantity · Observed", value: $draft.proposedQuantity, format: .number)
                    .keyboardType(.decimalPad)
                TextField("Unit · Observed", text: optionalText(\.proposedUnit))
                TextField("Price/unit · Observed", value: $draft.proposedPricePerUnit, format: .number)
                    .keyboardType(.numberPad)
                TextField("Total · Calculated", value: $draft.proposedTotalValue, format: .number)
                    .keyboardType(.numberPad)
                TextField("Notes", text: optionalText(\.proposedNotes), axis: .vertical)
            }
            if let failure = draft.failureMessage {
                Section("Needs manual review") { Text(failure).foregroundStyle(.secondary) }
            }
            if let errorMessage { Section { Text(errorMessage).foregroundStyle(.red) } }
            Section {
                Button("Discard proposal", role: .destructive) { discard() }
                    .frame(maxWidth: .infinity).disabled(draft.status != .pending)
            }
        }
        .navigationTitle("Review proposal")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button { confirm() } label: {
                Label(didConfirm ? "Activity saved" : "Confirm activity", systemImage: didConfirm ? "checkmark.circle.fill" : "checkmark")
                    .frame(maxWidth: .infinity)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .controlSize(.large)
            .accessibilityIdentifier("confirm-activity-button")
            .disabled(draft.status != .pending || didConfirm)
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(.regularMaterial)
        }
        .onChange(of: draft.proposedQuantity) { _, _ in recomputeTotal() }
        .onChange(of: draft.proposedPricePerUnit) { _, _ in recomputeTotal() }
        .sensoryFeedback(.success, trigger: didConfirm)
    }

    @ViewBuilder private var sourceSection: some View {
        Section("Original evidence") {
            if let data = draft.evidence?.imageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 220).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            if let raw = draft.evidence?.rawText { Text(raw).textSelection(.enabled) }
            Label("Source stays attached", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var dateBinding: Binding<Date> {
        Binding(get: { draft.proposedDate ?? .now }, set: { draft.proposedDate = $0; draft.wasEditedByUser = true })
    }

    private func optionalText(_ keyPath: ReferenceWritableKeyPath<ExtractionDraft, String?>) -> Binding<String> {
        Binding(get: { draft[keyPath: keyPath] ?? "" }, set: { draft[keyPath: keyPath] = $0.isEmpty ? nil : $0; draft.wasEditedByUser = true })
    }

    private func recomputeTotal() {
        if let quantity = draft.proposedQuantity, let price = draft.proposedPricePerUnit {
            draft.proposedTotalValue = Int((quantity * Double(price)).rounded())
        }
        draft.wasEditedByUser = true
    }

    private func confirm() {
        do {
            let activity = try Activity.confirm(draft: draft, in: modelContext)
            let event = ConfirmationCascadeEvent(
                activityID: activity.id,
                draftID: draft.id,
                cropID: activity.cropID,
                cropName: cropName(for: activity),
                cropType: crops.first(where: { $0.id == activity.cropID })?.type,
                amount: activity.activityType == .sell ? activity.totalValue : nil,
                month: activity.date
            )
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                didConfirm = true
            }
            ConfirmationCascadeCenter.prepare(event)
            Task { @MainActor in
                try? await Task.sleep(for: reduceMotion ? .milliseconds(80) : .milliseconds(260))
                dismiss()
                onConfirmed?(activity)
                try? await Task.sleep(for: reduceMotion ? .milliseconds(40) : .milliseconds(140))
                ConfirmationCascadeCenter.post(event)
            }
        } catch { errorMessage = error.localizedDescription }
    }

    private func cropName(for activity: Activity) -> String {
        guard let cropID = activity.cropID else { return "Farm" }
        return crops.first(where: { $0.id == cropID })?.type.displayName ?? "Farm"
    }

    private func discard() {
        draft.status = .discarded
        do { try modelContext.save(); dismiss() } catch { errorMessage = error.localizedDescription }
    }

    private func label(_ type: ActivityType) -> String {
        switch type {
        case .sell: "Sell"; case .fertilize: "Fertilize"; case .harvest: "Harvest"; case .spray: "Spray"
        case .trim: "Trim"; case .buyInput: "Buy input"; case .transferMoney: "Transfer money"; case .observation: "Observation"
        }
    }
}
