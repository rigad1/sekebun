import SwiftData
import SwiftUI
import UIKit

struct ReviewProposalView: View {
    private enum FocusedElement: Hashable {
        case reviewHeading
        case confirmationError
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sekebunPresentationTiming) private var presentationTiming
    @Query(sort: \Farm.name) private var allFarms: [Farm]
    @Query(sort: \Crop.name) private var allCrops: [Crop]
    let activeFarmID: UUID?
    @Bindable var draft: ExtractionDraft
    var onConfirmed: ((Activity) -> Void)?
    @State private var errorMessage: String?
    @State private var isConfirming = false
    @State private var didConfirm = false
    @State private var isRetrying = false
    @State private var filedReceipt: String?
    @State private var showsFullSource = false
    @State private var isEditing = false
    @AccessibilityFocusState private var focusedElement: FocusedElement?

    private var farms: [Farm] {
        FarmRouting.reviewFarmChoices(activeFarmID: activeFarmID, from: allFarms)
    }
    private var crops: [Crop] {
        FarmRouting.reviewCropChoices(
            activeFarmID: activeFarmID,
            proposedFarmID: draft.proposedFarmID,
            from: allCrops
        )
    }

    /// Review is a comparison, not a form.
    ///
    /// The owner is holding someone else's message against what Sekebun wants to write
    /// down, so the screen shows exactly that: the source verbatim, then the proposed
    /// record as a printed receipt. A correct reading can be confirmed without opening
    /// a single field; the editor stays folded away until something is actually wrong.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SekebunVisualLanguage.sectionGap) {
                sourceCard
                    .sekebunEntrance(0)
                receiptCard
                    .sekebunEntrance(1)
                editorSection
                    .sekebunEntrance(2)
                lifecycleSection
                if let errorMessage {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(SekebunVisualLanguage.signal)
                        Text(errorMessage)
                            .font(SekebunTypography.body)
                            .foregroundStyle(SekebunVisualLanguage.signal)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sekebunPanel(fill: SekebunVisualLanguage.signalWash)
                    .accessibilityFocused($focusedElement, equals: .confirmationError)
                    .accessibilityIdentifier("confirmation-save-error")
                }
            }
            .padding(.horizontal, SekebunVisualLanguage.screenInset)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { actionBar }
        .onChange(of: draft.proposedQuantity) { _, _ in recomputeTotal() }
        .onChange(of: draft.proposedPricePerUnit) { _, _ in recomputeTotal() }
        .sensoryFeedback(SekebunHaptic.confirmed, trigger: didConfirm)
        .sensoryFeedback(SekebunHaptic.disclosure, trigger: isEditing)
        .sheet(isPresented: $showsFullSource) {
            FullSourceEvidenceView(evidence: draft.evidence)
        }
        .task {
            guard focusedElement == nil else { return }
            focusedElement = .reviewHeading
            // A proposal missing a consequential field cannot be confirmed blind, so
            // the editor opens itself rather than hiding the gap behind a fold.
            if needsInput { isEditing = true }
        }
    }

    // MARK: - Source

    /// The message, as it was written. Rendered as a quotation so it reads as someone
    /// else's words rather than as app copy.
    private var sourceCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SekebunSectionLabel("Source", systemImage: "quote.opening")
                .accessibilityIdentifier("review-source-section")

            VStack(alignment: .leading, spacing: 10) {
                if let data = draft.evidence?.imageData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 170)
                        .clipShape(
                            RoundedRectangle(
                                cornerRadius: SekebunVisualLanguage.elementCorner,
                                style: .continuous
                            )
                        )
                        .accessibilityLabel("Source image preview")
                }

                if let raw = draft.evidence?.rawText, !raw.isEmpty {
                    Text(verbatim: raw)
                        .font(SekebunTypography.rowTitle)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("source-preview-text")
                } else {
                    Text("No readable text. The original is still preserved.")
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                }

                SekebunRule()

                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text(sourceProvenance)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    Button { showsFullSource = true } label: {
                        HStack(spacing: 3) {
                            Text("Full source")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .font(SekebunTypography.chip)
                        .foregroundStyle(SekebunVisualLanguage.accent)
                    }
                    .buttonStyle(SekebunPressStyle())
                    .accessibilityHint("Opens the complete original evidence without changing it.")
                    .accessibilityIdentifier("view-full-source-button")
                }
            }
            .padding(11)
            .sekebunGlassCard()
        }
    }

    private var sourceProvenance: String {
        let sender = draft.evidence?.sender ?? "Captured in Sekebun"
        let captured = draft.evidence.map { SekebunFormatters.day($0.capturedAt) } ?? ""
        return [sender, captured].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: - Receipt

    /// What will be written, set as a receipt so the arithmetic is visible at a glance
    /// and the destination is part of the same object rather than a separate section.
    private var receiptCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            SekebunSectionLabel("Proposed record", systemImage: "doc.text") {
                Text(draft.modelUsed == "deterministic-demo" ? "Demo" : "AI")
                    .font(SekebunTypography.chip)
                    .foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("review-proposal-section")

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 9) {
                    SekebunGlyphWell(
                        systemImage: draft.proposedActivityType?.symbolName ?? "questionmark",
                        tint: SekebunVisualLanguage.accent,
                        size: 28
                    )
                    Text(proposedRecordName)
                        .font(SekebunTypography.rowTitleStrong)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 11)
                .accessibilityIdentifier("review-proposal-summary")

                if draft.proposedActivityType == .sell {
                    Text(
                        EvidenceReviewPresentation.saleEquation(
                            quantity: draft.proposedQuantity,
                            unit: draft.proposedUnit,
                            pricePerUnit: draft.proposedPricePerUnit,
                            totalValue: draft.proposedTotalValue,
                            paymentState: draft.proposedPaymentState
                        )
                    )
                    .font(SekebunTypography.data)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 9)
                    .accessibilityIdentifier("sale-equation")
                }

                SekebunRule()

                receiptLine("Quantity", value: quantityLine)
                if draft.proposedActivityType == .sell {
                    receiptLine("Unit price", value: unitPriceLine)
                }
                receiptLine("Total", value: totalLine, isEmphasised: true)
                if draft.proposedActivityType == .sell {
                    receiptLine(
                        "Payment",
                        value: EvidenceReviewPresentation.paymentLabel(for: draft.proposedPaymentState),
                        isSignal: (draft.proposedPaymentState ?? .unpaid) != .paid
                    )
                }

                SekebunRule()

                HStack(spacing: 7) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text(destinationSummary)
                        .font(SekebunTypography.provenance)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    Text(draft.proposedDate.map { SekebunFormatters.day($0) } ?? "No date")
                        .font(SekebunTypography.provenance.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 10)
            }
            .padding(11)
            .sekebunGlassCard()
        }
    }

    private func receiptLine(
        _ label: String,
        value: String,
        isEmphasised: Bool = false,
        isSignal: Bool = false
    ) -> some View {
        HStack {
            Text(label)
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(
                    isEmphasised
                        ? SekebunTypography.metricCompact
                        : SekebunTypography.data.weight(.medium)
                )
                .foregroundStyle(isSignal ? SekebunVisualLanguage.signal : .primary)
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }

    private var quantityLine: String {
        guard let quantity = draft.proposedQuantity else { return "Not recorded" }
        if draft.proposedUnit?.lowercased() == "kg" {
            return SekebunFormatters.weight(kilograms: quantity)
        }
        let value = quantity.formatted(.number.precision(.fractionLength(0...1)))
        return draft.proposedUnit.map { value + " " + $0 } ?? value
    }

    private var unitPriceLine: String {
        guard let price = draft.proposedPricePerUnit else { return "Not recorded" }
        let unit = draft.proposedUnit.map { "/" + $0 } ?? ""
        return SekebunFormatters.moneyExact(price) + unit
    }

    private var totalLine: String {
        draft.proposedTotalValue.map(SekebunFormatters.moneyExact) ?? "Not recorded"
    }

    // MARK: - Editor

    /// Folded away by default. A proposal the owner agrees with should cost one tap,
    /// not a scroll through eight form rows.
    private var editorSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                    isEditing.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Text(isEditing ? "Hide details" : "Adjust details")
                        .font(SekebunTypography.chip)
                        .foregroundStyle(SekebunVisualLanguage.accent)
                    Image(systemName: isEditing ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(SekebunVisualLanguage.accent)
                    Spacer(minLength: 0)
                    if needsInput {
                        SekebunChip(
                            title: "Needs input",
                            systemImage: "exclamationmark",
                            tint: SekebunVisualLanguage.signal
                        )
                    }
                }
                .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("review-adjust-toggle")

            if isEditing {
                VStack(spacing: 0) {
                    editorRow("Activity", origin: .inferred) {
                        Picker("", selection: activityTypeBinding) {
                            Text("Needs input").tag(ActivityType?.none)
                            ForEach(ActivityType.allCases, id: \.self) { Text(label($0)).tag(Optional($0)) }
                        }
                        .labelsHidden()
                    }
                    // A category belongs only to a record whose kind can carry it, so
                    // the row appears with the kind rather than sitting there greyed out.
                    if let type = draft.proposedActivityType, Activity.carriesCost(type) {
                        SekebunRule()
                        editorRow("Cost category", origin: .inferred) {
                            Picker("", selection: costCategoryBinding) {
                                Text("Uncategorised").tag(CostCategory?.none)
                                ForEach(CostCategory.allCases, id: \.self) {
                                    Text($0.displayName).tag(Optional($0))
                                }
                            }
                            .labelsHidden()
                        }
                    }
                    if draft.proposedActivityType == .observation {
                        SekebunRule()
                        editorRow("Observation", origin: .inferred) {
                            Picker("", selection: observationCategoryBinding) {
                                Text("Uncategorised").tag(ObservationCategory?.none)
                                ForEach(ObservationCategory.allCases, id: \.self) {
                                    Text($0.displayName).tag(Optional($0))
                                }
                            }
                            .labelsHidden()
                        }
                    }
                    SekebunRule()
                    editorRow("Date", origin: .inferred) {
                        DatePicker("", selection: dateBinding, displayedComponents: .date)
                            .labelsHidden()
                    }
                    SekebunRule()
                    editorRow("Quantity", origin: .observed) {
                        TextField("0", value: $draft.proposedQuantity, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    SekebunRule()
                    editorRow("Unit", origin: .observed) {
                        TextField("kg", text: optionalText(\.proposedUnit))
                            .multilineTextAlignment(.trailing)
                    }
                    SekebunRule()
                    editorRow("Price/unit", origin: .observed) {
                        TextField("0", value: $draft.proposedPricePerUnit, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    SekebunRule()
                    editorRow("Total", origin: .calculated) {
                        TextField("0", value: $draft.proposedTotalValue, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    if draft.proposedActivityType == .sell {
                        SekebunRule()
                        editorRow("Payment", origin: .observed) {
                            Picker("", selection: paymentStateBinding) {
                                Text("Not recorded").tag(PaymentState?.none)
                                ForEach(PaymentState.allCases, id: \.self) { state in
                                    Text(state.displayName).tag(Optional(state))
                                }
                            }
                            .labelsHidden()
                        }
                    }
                    SekebunRule()
                    editorRow("Farm", origin: .observed) {
                        Picker("", selection: farmBinding) {
                            Text("Unassigned").tag(UUID?.none)
                            ForEach(farms) { Text($0.displayName).tag(Optional($0.id)) }
                        }
                        .labelsHidden()
                    }
                    SekebunRule()
                    editorRow("Crop", origin: .observed) {
                        Picker("", selection: cropBinding) {
                            Text("Farm-wide").tag(UUID?.none)
                            ForEach(availableCrops) { Text($0.name).tag(Optional($0.id)) }
                        }
                        .labelsHidden()
                        .disabled(draft.proposedFarmID == nil)
                    }
                    // The row appears only once the chosen crop actually has zones,
                    // so a crop without blocks never shows an empty picker.
                    if !availableBlocks.isEmpty {
                        SekebunRule()
                        editorRow("Block", origin: .observed) {
                            Picker("", selection: blockBinding) {
                                Text("Whole crop").tag(UUID?.none)
                                ForEach(availableBlocks) { block in
                                    Text(block.displayLabel).tag(Optional(block.id))
                                }
                            }
                            .labelsHidden()
                        }
                    }
                    SekebunRule()
                    editorRow("Notes", origin: .observed) {
                        TextField("None", text: optionalText(\.proposedNotes), axis: .vertical)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(1...4)
                    }
                }
                .padding(.horizontal, 11)
                .sekebunPanel()

                HStack(spacing: 12) {
                    originLegend(.observed, "read from source")
                    originLegend(.inferred, "proposed")
                    originLegend(.calculated, "computed")
                }
                .padding(.top, 2)

                Text("Crop choices are limited to the selected farm. Unassigned is safer than guessing.")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func editorRow<Control: View>(
        _ title: String,
        origin: FieldOrigin,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: origin.symbolName)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.tertiary)
                .frame(width: 12)
            Text(title)
                .font(SekebunTypography.rowTitle)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            control()
                .font(SekebunTypography.data)
        }
        .frame(minHeight: SekebunVisualLanguage.minimumTapTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(origin.description)")
    }

    private func originLegend(_ origin: FieldOrigin, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: origin.symbolName)
                .font(.system(size: 8, weight: .medium))
            Text(text)
        }
        .font(SekebunTypography.provenance)
        .foregroundStyle(.tertiary)
    }

    /// A proposal cannot be confirmed without these, so their absence opens the editor.
    private var needsInput: Bool {
        draft.proposedFarmID == nil || draft.proposedActivityType == nil || draft.proposedDate == nil
    }

    // MARK: - Actions

    private var actionBar: some View {
        VStack(spacing: 8) {
            if let filedReceipt {
                Label(filedReceipt, systemImage: "checkmark.seal.fill")
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(SekebunVisualLanguage.accent)
            }

            HStack(spacing: 8) {
                Button { fileOnly() } label: {
                    Text("File only")
                        .font(SekebunTypography.rowTitleStrong)
                        .foregroundStyle(isFileable ? Color.primary : Color.secondary)
                        .frame(maxWidth: 116, minHeight: 46)
                        .sekebunPanel(cornerRadius: SekebunVisualLanguage.elementCorner)
                }
                .buttonStyle(SekebunPressStyle())
                .disabled(!isFileable)
                .accessibilityHint("Keeps the original evidence without creating a farm record.")
                .accessibilityIdentifier("file-only-button")

                Button { confirm() } label: {
                    HStack(spacing: 7) {
                        Image(systemName: didConfirm ? "checkmark.seal.fill" : "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .contentTransition(.symbolEffect(.replace))
                        Text(confirmButtonTitle)
                            .font(SekebunTypography.rowTitleStrong)
                    }
                    .foregroundStyle(canConfirm ? Color.white : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(
                        canConfirm ? SekebunVisualLanguage.accent : SekebunVisualLanguage.surface,
                        in: RoundedRectangle(
                            cornerRadius: SekebunVisualLanguage.elementCorner,
                            style: .continuous
                        )
                    )
                }
                .buttonStyle(SekebunPressStyle())
                .disabled(!canConfirm)
                .accessibilityIdentifier("confirm-activity-button")
            }

            Button("Discard proposal", role: .destructive) { discard() }
                .font(SekebunTypography.provenance)
                .disabled(draft.status != .pending)
        }
        .padding(.horizontal, SekebunVisualLanguage.screenInset)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.bar)
    }

    private var canConfirm: Bool {
        draft.status == .pending && !isConfirming && !didConfirm
    }

    // MARK: - Lifecycle states

    @ViewBuilder private var lifecycleSection: some View {
        if draft.status == .failed, let failure = draft.failureMessage {
            VStack(alignment: .leading, spacing: 9) {
                SekebunSectionLabel("Needs attention", systemImage: "exclamationmark.triangle")
                VStack(alignment: .leading, spacing: 10) {
                    Text(failure)
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button(isRetrying ? "Trying again…" : "Try again") { retry() }
                            .font(SekebunTypography.chip)
                            .disabled(isRetrying)
                            .accessibilityIdentifier("retry-extraction-button")
                        Button("Review manually") { beginManualReview() }
                            .font(SekebunTypography.chip)
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sekebunPanel()
            }
        }

        if draft.status == .duplicate {
            VStack(alignment: .leading, spacing: 9) {
                SekebunSectionLabel("Possible duplicate", systemImage: "doc.on.doc")
                VStack(alignment: .leading, spacing: 10) {
                    Text("This source is saved as a duplicate of earlier evidence. It will not create a farm record unless you deliberately review it.")
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Review this copy") { beginManualReview() }
                        .font(SekebunTypography.chip)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sekebunPanel()
            }
        }

        if draft.status == .filed {
            Label("Original evidence saved. No farm record was created.", systemImage: "archivebox.fill")
                .font(SekebunTypography.provenance)
                .foregroundStyle(.secondary)
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sekebunPanel()
        }
    }

    private var proposedRecordName: String {
        EvidenceReviewPresentation.inboxTitle(
            for: draft.proposedActivityType,
            cropName: proposedCropName,
            evidenceKind: draft.evidence?.kind,
            failureMessage: draft.failureMessage
        )
    }

    private var isFileable: Bool {
        draft.status == .pending || draft.status == .failed || draft.status == .duplicate
    }

    private var proposedSummary: String {
        EvidenceReviewPresentation.proposalSummary(
            activityType: draft.proposedActivityType,
            cropName: proposedCropName,
            quantity: draft.proposedQuantity,
            unit: draft.proposedUnit,
            pricePerUnit: draft.proposedPricePerUnit,
            totalValue: draft.proposedTotalValue,
            paymentState: draft.proposedPaymentState
        )
    }

    private var proposedCropName: String {
        guard let cropID = draft.proposedCropID else { return "Farm-wide" }
        return allCrops.first(where: { $0.id == cropID })?.name ?? "Unknown crop"
    }

    private var destinationSummary: String {
        guard let farmID = draft.proposedFarmID else { return "Unassigned" }
        let farmName = allFarms.first(where: { $0.id == farmID })?.displayName ?? "Selected farm"
        guard let cropID = draft.proposedCropID else { return farmName + " · Farm-wide" }
        let crop = allCrops.first(where: { $0.id == cropID })
        let cropName = crop?.name ?? "Unknown crop"
        guard let blockID = draft.proposedBlockID,
              let block = crop?.blocks.first(where: { $0.id == blockID })
        else { return farmName + " · " + cropName }
        return farmName + " · " + cropName + " · " + block.displayLabel
    }

    private var paymentStateBinding: Binding<PaymentState?> {
        Binding(
            get: { draft.proposedPaymentState },
            set: {
                draft.proposedPaymentState = $0
                draft.wasEditedByUser = true
            }
        )
    }

    /// Changing the kind of record drops a category the new kind cannot carry — a
    /// sale has no cost category, and a fertilizer purchase is not an observation.
    private var activityTypeBinding: Binding<ActivityType?> {
        Binding(
            get: { draft.proposedActivityType },
            set: { type in
                draft.proposedActivityType = type
                if type.map(Activity.carriesCost(_:)) != true {
                    draft.proposedCostCategory = nil
                }
                if type != .observation {
                    draft.proposedObservationCategory = nil
                }
                draft.wasEditedByUser = true
            }
        )
    }

    private var costCategoryBinding: Binding<CostCategory?> {
        Binding(
            get: { draft.proposedCostCategory },
            set: { draft.proposedCostCategory = $0; draft.wasEditedByUser = true }
        )
    }

    private var observationCategoryBinding: Binding<ObservationCategory?> {
        Binding(
            get: { draft.proposedObservationCategory },
            set: { draft.proposedObservationCategory = $0; draft.wasEditedByUser = true }
        )
    }

    private var dateBinding: Binding<Date> {
        Binding(get: { draft.proposedDate ?? .now }, set: { draft.proposedDate = $0; draft.wasEditedByUser = true })
    }

    private var availableCrops: [Crop] {
        crops.sorted { $0.type.presentationOrder < $1.type.presentationOrder }
    }

    private var availableBlocks: [Block] {
        FarmRouting.reviewBlockChoices(proposedCropID: draft.proposedCropID, from: crops)
    }

    private var farmBinding: Binding<UUID?> {
        Binding(
            get: { draft.proposedFarmID },
            set: { farmID in
                let permittedFarmID = farmID.flatMap { candidate in
                    farms.contains(where: { $0.id == candidate }) ? candidate : nil
                }
                draft.proposedFarmID = permittedFarmID
                if let cropID = draft.proposedCropID,
                   !allCrops.contains(where: { $0.id == cropID && $0.farmID == permittedFarmID }) {
                    draft.proposedCropID = nil
                }
                dropBlockUnlessItBelongsToTheChosenCrop()
                draft.wasEditedByUser = true
            }
        )
    }

    /// A block is a zone inside one crop. Whenever the crop moves — directly or
    /// because the farm moved — a block that no longer belongs is dropped rather
    /// than carried into a destination it was never recorded against.
    private var cropBinding: Binding<UUID?> {
        Binding(
            get: { draft.proposedCropID },
            set: { cropID in
                draft.proposedCropID = cropID
                dropBlockUnlessItBelongsToTheChosenCrop()
                draft.wasEditedByUser = true
            }
        )
    }

    private var blockBinding: Binding<UUID?> {
        Binding(
            get: { draft.proposedBlockID },
            set: { blockID in
                let permitted = FarmRouting.reviewBlockChoices(
                    proposedCropID: draft.proposedCropID,
                    from: crops
                )
                draft.proposedBlockID = blockID.flatMap { candidate in
                    permitted.contains(where: { $0.id == candidate }) ? candidate : nil
                }
                draft.wasEditedByUser = true
            }
        )
    }

    private func dropBlockUnlessItBelongsToTheChosenCrop() {
        guard let blockID = draft.proposedBlockID else { return }
        let permitted = FarmRouting.reviewBlockChoices(
            proposedCropID: draft.proposedCropID,
            from: allCrops
        )
        if !permitted.contains(where: { $0.id == blockID }) {
            draft.proposedBlockID = nil
        }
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
        guard !isConfirming, !didConfirm, draft.status == .pending else { return }
        isConfirming = true
        errorMessage = nil

        do {
            // Save owner corrections first so a later confirmation-save rollback
            // cannot erase the values they just reviewed or detach the source.
            if modelContext.hasChanges {
                try modelContext.save()
            }
            let wasAlreadyConfirmed = draft.confirmedActivityID != nil
            let activity = try Activity.confirm(draft: draft, in: modelContext)
            let farmName = allFarms.first(where: { $0.id == activity.farmID })?.name ?? "Selected farm"
            let crop = activity.cropID.flatMap { cropID in
                allCrops.first(where: { $0.id == cropID })
            }
            let event = ConfirmationCascadeEvent(
                activityID: activity.id,
                draftID: draft.id,
                farmID: activity.farmID,
                farmName: farmName,
                cropID: activity.cropID,
                cropName: crop?.name ?? "Farm-wide",
                cropType: crop?.type,
                activityType: activity.activityType,
                amount: activity.activityType == .sell ? activity.totalValue : nil,
                month: activity.date,
                origin: onConfirmed == nil ? .inbox : .capture
            )
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                didConfirm = true
            }
            ConfirmationCascadeCenter.postIfNew(
                event,
                wasAlreadyConfirmed: wasAlreadyConfirmed
            )
            Task { @MainActor in
                try? await Task.sleep(
                    for: reduceMotion ? .milliseconds(20) : presentationTiming.confirmationSettleDelay
                )
                if let onConfirmed {
                    onConfirmed(activity)
                } else {
                    dismiss()
                }
            }
        } catch {
            let failure = ConfirmationFailurePresentation.make(error: error)
            errorMessage = failure.message
            isConfirming = false
            Task { @MainActor in
                await Task.yield()
                focusedElement = .confirmationError
            }
        }
    }

    private func retry() {
        guard draft.status == .failed, !isRetrying else { return }
        isRetrying = true
        errorMessage = nil
        Task { @MainActor in
            await SharedInboxImporter.retry(
                draft: draft,
                in: modelContext,
                activeFarmID: activeFarmID,
                extractor: { input, destination in
                    await ExtractionService.shared.extract(input, destination: destination)
                }
            )
            isRetrying = false
        }
    }

    private func beginManualReview() {
        draft.beginManualReview()
        do { try modelContext.save() } catch { errorMessage = error.localizedDescription }
    }

    private func fileOnly() {
        guard isFileable else { return }
        do {
            try ExtractionDraft.fileOnly(draft: draft, in: modelContext)
            filedReceipt = "Evidence filed. No farm record was created."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var confirmButtonTitle: String {
        if didConfirm { return "Activity saved" }
        if isConfirming { return "Saving activity…" }
        return "Confirm and save"
    }

    private func discard() {
        draft.status = .discarded
        do { try modelContext.save(); dismiss() } catch { errorMessage = error.localizedDescription }
    }

    private func label(_ type: ActivityType) -> String {
        switch type {
        case .sell: "Sell"; case .fertilize: "Fertilize"; case .harvest: "Harvest"; case .spray: "Spray"
        case .trim: "Trim"; case .buyInput: "Buy input"; case .transferMoney: "Transfer money"; case .observation: "Observation"
        case .clearLand: "Clear land"; case .plant: "Plant"
        }
    }
}

private struct FullSourceEvidenceView: View {
    @Environment(\.dismiss) private var dismiss
    let evidence: SourceEvidence?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let evidence {
                        if let data = evidence.imageData, let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner))
                                .accessibilityLabel("Complete source image")
                        }

                        if let rawText = evidence.rawText, !rawText.isEmpty {
                            Text(verbatim: rawText)
                                .font(.body)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("full-source-text")
                        }

                        LabeledContent("Source kind", value: evidence.kind.rawValue.capitalized)
                        if let sender = evidence.sender, !sender.isEmpty {
                            LabeledContent("From", value: sender)
                        }
                        LabeledContent("Captured", value: SekebunFormatters.fullDate.string(from: evidence.capturedAt))
                        Label("This is the immutable original evidence.", systemImage: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("The original evidence is unavailable.")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationTitle("Source evidence")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// Where a value came from. Shown as a mark beside the field rather than a suffix in
/// its label, with one legend explaining all three.
enum FieldOrigin {
    case observed
    case inferred
    case calculated

    var symbolName: String {
        switch self {
        case .observed: "eye"
        case .inferred: "sparkles"
        case .calculated: "equal"
        }
    }

    var description: String {
        switch self {
        case .observed: "read from the source"
        case .inferred: "proposed by Sekebun"
        case .calculated: "computed from other fields"
        }
    }
}
