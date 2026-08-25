import CryptoKit
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct CaptureFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sekebunPresentationTiming) private var presentationTiming
    @Query(sort: \Farm.createdAt) private var farms: [Farm]
    @Query(sort: \Crop.createdAt) private var crops: [Crop]

    let activeFarmID: UUID?
    let prefill: CapturePrefill?
    let hintActivityType: ActivityType?
    let startWithSample: Bool
    let extractor: CaptureExtractionCoordinator.Extractor
    let onDraftReady: (ExtractionDraft) -> Void

    @State private var text: String
    @State private var photoItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var phase: Phase = .compose
    @State private var errorMessage: String?
    @State private var didLoadInitialSample = false
    @State private var isDemoFixtureLoaded = false
    @State private var processingSourceKind: EvidenceKind?
    @State private var showsProcessingStatus = false
    @AccessibilityFocusState private var sourceSaveErrorIsFocused: Bool
    @AccessibilityFocusState private var processingStatusIsFocused: Bool

    init(
        activeFarmID: UUID?,
        prefill: CapturePrefill? = nil,
        hintActivityType: ActivityType? = nil,
        startWithSample: Bool = false,
        extractor: @escaping CaptureExtractionCoordinator.Extractor = { input, destination in
            await ExtractionService.shared.extract(input, destination: destination)
        },
        onDraftReady: @escaping (ExtractionDraft) -> Void = { _ in }
    ) {
        self.activeFarmID = activeFarmID
        self.prefill = prefill
        self.hintActivityType = hintActivityType
        self.startWithSample = startWithSample
        self.extractor = extractor
        self.onDraftReady = onDraftReady
        _farms = Query(
            filter: FarmRouting.farmPredicate(activeFarmID: activeFarmID),
            sort: \Farm.createdAt
        )
        _crops = Query(
            filter: FarmRouting.cropPredicate(activeFarmID: activeFarmID),
            sort: \Crop.createdAt
        )
        _text = State(initialValue: prefill?.suggestedText ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Context") {
                    LabeledContent("Farm", value: activeFarmName ?? "Unassigned")
                    if let prefill {
                        LabeledContent("Crop", value: prefill.cropName)
                        LabeledContent("Activity", value: prefill.activityType.displayName)
                    } else if let hintActivityType {
                        LabeledContent("Crop", value: "Unassigned")
                        LabeledContent("Activity", value: hintActivityType.displayName)
                    }
                }

                Section("Field update") {
                    TextField("Describe what happened…", text: $text, axis: .vertical)
                        .lineLimit(4...8)
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(imageData == nil ? "Add photo or screenshot" : "Change image", systemImage: "photo.badge.plus")
                            .symbolRenderingMode(.monochrome)
                            .foregroundStyle(SekebunVisualLanguage.accent)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .tint(SekebunVisualLanguage.accent)
                    .buttonStyle(CapturePressStyle())
                    if let imageData, let image = UIImage(data: imageData) {
                        Image(uiImage: image)
                            .resizable().scaledToFit().frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner))
                            .overlay {
                                RoundedRectangle(cornerRadius: SekebunVisualLanguage.elementCorner)
                                    .stroke(.primary.opacity(0.10), lineWidth: 1)
                            }
                            .accessibilityLabel("Selected source image")
                    }
                }

                Section {
                    Label(
                        "Your original evidence is preserved. You confirm every field before anything is saved.",
                        systemImage: "lock.fill"
                    )
                    .font(SekebunTypography.caption)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.secondary)
                }

                if prefill == nil {
                    Section("Demo") {
                        Button {
                            loadDemoFixture()
                        } label: {
                            Label("Try a sample report", systemImage: "message.badge.waveform")
                                .symbolRenderingMode(.monochrome)
                                .foregroundStyle(SekebunVisualLanguage.accent)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .tint(SekebunVisualLanguage.accent)
                        .buttonStyle(CapturePressStyle())
                        .accessibilityIdentifier("capture-sample-report-button")

                        Text("Loads bundled synthetic evidence through the same extraction and review path.")
                            .font(SekebunTypography.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(SekebunVisualLanguage.signal)
                            .accessibilityFocused($sourceSaveErrorIsFocused)
                            .accessibilityIdentifier("capture-source-save-error")
                    }
                }
            }
            .navigationTitle("Add update")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(phase == .processing)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(phase == .processing ? "Reading…" : "Review") { Task { await submit() } }
                        .disabled(!canSubmit || phase == .processing)
                        .tint(SekebunVisualLanguage.accent)
                        .accessibilityIdentifier("capture-review-button")
                }
            }
            .interactiveDismissDisabled(phase == .processing)
            .onChange(of: activeFarmID) {
                guard phase == .processing else { return }
                showsProcessingStatus = false
                processingStatusIsFocused = false
            }
            .task {
                guard startWithSample, !didLoadInitialSample else { return }
                didLoadInitialSample = true
                loadDemoFixture()
            }
            .onChange(of: photoItem) { _, item in
                Task {
                    guard let raw = try? await item?.loadTransferable(type: Data.self),
                          let image = UIImage(data: raw) else { return }
                    imageData = image.jpegData(compressionQuality: 0.88)
                }
            }
            .overlay {
                if phase == .processing, showsProcessingStatus, let processingSourceKind {
                    TruthfulExtractionStatusView(sourceKind: processingSourceKind)
                        .accessibilityFocused($processingStatusIsFocused)
                        .transition(.opacity)
                }
            }
        }
    }

    private var canSubmit: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || imageData != nil }

    private var activeFarmName: String? {
        FarmRouting.farm(activeFarmID: activeFarmID, from: farms)?.name
    }

    @MainActor
    private func submit() async {
        errorMessage = nil
        let now = isDemoFixtureLoaded ? CP1Fixtures.asOfDate : Date()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        showsProcessingStatus = false
        phase = .processing
        let evidence = SourceEvidence(
            kind: imageData == nil ? .text : (trimmed.isEmpty ? .image : .screenshot),
            channel: .app,
            rawText: trimmed.isEmpty ? nil : trimmed,
            imageData: imageData,
            capturedAt: now,
            receivedAt: now,
            contentFingerprint: fingerprint(text: trimmed, imageData: imageData)
        )
        processingSourceKind = evidence.kind
        modelContext.insert(evidence)
        do {
            try modelContext.save()
        } catch {
            modelContext.delete(evidence)
            phase = .compose
            processingSourceKind = nil
            errorMessage = "Sekebun couldn't preserve this evidence. Check your storage and try again."
            sourceSaveErrorIsFocused = true
            return
        }

        let initiatingFarmID = activeFarmID
        guard let destination = FarmRouting.destination(
            activeFarmID: initiatingFarmID,
            farms: farms,
            crops: crops
        ) else {
            saveFallback(
                for: evidence,
                message: "Choose an active farm before assigning this evidence.",
                initiatingFarmID: initiatingFarmID
            )
            return
        }

        let resolution = await CaptureExtractionCoordinator.resolve(
            input: ExtractionInput(
                text: trimmed,
                imageData: imageData,
                imageMIMEType: "image/jpeg",
                capturedAt: now
            ),
            destination: destination,
            noticeableWait: presentationTiming.noticeableWait,
            timeout: .seconds(10),
            extractor: extractor
        ) {
            guard
                let initiatingFarmID,
                FarmScopedPresentationPolicy.mayPresent(
                    initiatingFarmID: initiatingFarmID,
                    activeFarmID: activeFarmID
                )
            else { return }
            withAnimation(SekebunMotionPolicy(reduceMotion: reduceMotion).animation(for: .disclosure)) {
                showsProcessingStatus = true
            }
            processingStatusIsFocused = true
        }

        switch resolution {
        case .outcome(let outcome):
            guard !outcome.proposals.isEmpty else {
                saveFallback(
                    for: evidence,
                    message: ExtractionServiceError.invalidResponse.localizedDescription,
                    initiatingFarmID: initiatingFarmID
                )
                return
            }
            let allowedCropIDs = Set(destination.crops.map(\.id))
            let prefilledCropID = prefill.flatMap { prefill in
                allowedCropIDs.contains(prefill.cropID) ? prefill.cropID : nil
            }
            let drafts = outcome.proposals.map { proposal in
                let draft = ExtractionDraft(
                    evidence: evidence,
                    proposedFarmID: proposal.farmID,
                    proposedCropID: prefilledCropID ?? proposal.cropID,
                    proposedBlockID: blockID(for: proposal, prefilledCropID: prefilledCropID),
                    proposedActivityType: prefill?.activityType ?? hintActivityType ?? proposal.activityType,
                    proposedDate: proposal.date,
                    proposedQuantity: proposal.quantity,
                    proposedUnit: proposal.unit,
                    proposedPricePerUnit: proposal.pricePerUnit,
                    proposedTotalValue: proposal.totalValue,
                    proposedPaymentState: proposal.paymentState,
                    proposedNotes: proposal.notes,
                    confidence: proposal.confidence,
                    modelUsed: outcome.model
                )
                draft.recordProposal(proposal, outcome: outcome)
                // A capture prefill is a local convenience, not an extraction
                // rewrite; the provenance snapshot above retains the proposal.
                draft.proposedCropID = prefilledCropID ?? proposal.cropID
                draft.proposedBlockID = blockID(for: proposal, prefilledCropID: prefilledCropID)
                draft.proposedActivityType = prefill?.activityType ?? hintActivityType ?? proposal.activityType
                return draft
            }
            for draft in drafts { modelContext.insert(draft) }
            do {
                try modelContext.save()
                finish(with: drafts[0], initiatingFarmID: initiatingFarmID)
            } catch {
                modelContext.rollback()
                saveFallback(
                    for: evidence,
                    message: "Sekebun couldn't save the extracted review. The original evidence is preserved.",
                    initiatingFarmID: initiatingFarmID
                )
            }
        case .timedOut:
            saveFallback(
                for: evidence,
                message: "Reading took too long. Review the preserved evidence manually.",
                initiatingFarmID: initiatingFarmID
            )
        }
    }

    /// A capture prefill can move the record to a different crop than the extractor
    /// chose. A block belongs to one crop, so it is dropped rather than carried
    /// across — unassigned is safer than a zone from the wrong crop.
    private func blockID(for proposal: ExtractionProposal, prefilledCropID: UUID?) -> UUID? {
        guard let blockID = proposal.blockID else { return nil }
        guard let prefilledCropID else { return blockID }
        return prefilledCropID == proposal.cropID ? blockID : nil
    }

    @MainActor
    private func saveFallback(
        for evidence: SourceEvidence,
        message: String,
        initiatingFarmID: UUID?
    ) {
        let draft = ExtractionDraft.manualFallback(evidence: evidence, failureMessage: message)
        modelContext.insert(draft)
        do {
            try modelContext.save()
            finish(with: draft, initiatingFarmID: initiatingFarmID)
        } catch {
            phase = .compose
            showsProcessingStatus = false
            errorMessage = "The evidence is preserved, but Sekebun couldn't prepare its review. Try again from Inbox."
            sourceSaveErrorIsFocused = true
        }
    }

    @MainActor
    private func finish(with draft: ExtractionDraft, initiatingFarmID: UUID?) {
        showsProcessingStatus = false
        processingSourceKind = nil
        guard activeFarmID == initiatingFarmID else {
            dismiss()
            return
        }
        onDraftReady(draft)
    }

    private func fingerprint(text: String, imageData: Data?) -> String {
        var data = Data(text.utf8)
        if let imageData { data.append(imageData) }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func loadDemoFixture() {
        isDemoFixtureLoaded = true
        imageData = nil
        text = "Jual 1,850 kg TBS @ Rp 2.350. Pembayaran belum masuk."
        errorMessage = nil
    }

    private enum Phase { case compose, processing }
}

@MainActor
enum CaptureExtractionCoordinator {
    typealias Extractor = (ExtractionInput, ExtractionDestination) async -> ExtractionOutcome

    enum Resolution {
        case outcome(ExtractionOutcome)
        case timedOut
    }

    private enum Event {
        case outcome(ExtractionOutcome)
        case noticeableWait
        case timedOut
    }

    static func resolve(
        input: ExtractionInput,
        destination: ExtractionDestination,
        noticeableWait: Duration,
        timeout: Duration,
        extractor: @escaping Extractor,
        onNoticeableWait: @escaping @MainActor () -> Void
    ) async -> Resolution {
        await withTaskGroup(of: Event.self, returning: Resolution.self) { group in
            group.addTask { .outcome(await extractor(input, destination)) }
            group.addTask {
                do {
                    try await Task.sleep(for: noticeableWait)
                    return .noticeableWait
                } catch {
                    return .timedOut
                }
            }
            group.addTask {
                do {
                    try await Task.sleep(for: timeout)
                    return .timedOut
                } catch {
                    return .timedOut
                }
            }

            var revealed = false
            while let event = await group.next() {
                guard !Task.isCancelled else {
                    group.cancelAll()
                    return .timedOut
                }
                switch event {
                case .outcome(let outcome):
                    group.cancelAll()
                    return .outcome(outcome)
                case .noticeableWait where !revealed:
                    revealed = true
                    onNoticeableWait()
                case .noticeableWait:
                    break
                case .timedOut:
                    group.cancelAll()
                    return .timedOut
                }
            }
            return .timedOut
        }
    }
}

private struct CapturePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
