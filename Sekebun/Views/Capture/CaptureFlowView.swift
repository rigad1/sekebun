import CryptoKit
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct CaptureFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Farm.createdAt) private var farms: [Farm]
    @Query(sort: \Crop.createdAt) private var crops: [Crop]

    let prefill: CapturePrefill?
    let startWithSample: Bool
    let onDraftReady: (ExtractionDraft) -> Void

    @State private var text: String
    @State private var photoItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var phase: Phase = .compose
    @State private var errorMessage: String?
    @State private var didLoadInitialSample = false
    @State private var theaterSource: ExtractionTheaterSource?
    @State private var theaterStage: ExtractionTheaterStage = .scanning

    init(
        prefill: CapturePrefill? = nil,
        startWithSample: Bool = false,
        onDraftReady: @escaping (ExtractionDraft) -> Void = { _ in }
    ) {
        self.prefill = prefill
        self.startWithSample = startWithSample
        self.onDraftReady = onDraftReady
        _text = State(initialValue: prefill?.suggestedText ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if let prefill {
                    Section("Context") {
                        LabeledContent("Crop", value: prefill.cropName)
                        LabeledContent("Activity", value: prefill.activityType.displayName)
                    }
                }

                Section("Field update") {
                    TextField("Describe what happened…", text: $text, axis: .vertical)
                        .lineLimit(4...8)
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(imageData == nil ? "Add photo or screenshot" : "Change image", systemImage: "photo.badge.plus")
                            .symbolRenderingMode(.monochrome)
                            .foregroundStyle(.green)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .tint(.green)
                    .buttonStyle(CapturePressStyle())
                    if let imageData, let image = UIImage(data: imageData) {
                        Image(uiImage: image)
                            .resizable().scaledToFit().frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(.primary.opacity(0.10), lineWidth: 1)
                            }
                            .accessibilityLabel("Selected source image")
                    }
                }

                Section {
                    Label("Original text and image stay attached to the activity", systemImage: "lock.fill")
                        .font(.caption).symbolRenderingMode(.monochrome).foregroundStyle(.secondary)
                    Label("AI suggests. You review every field before anything is saved.", systemImage: "sparkles")
                        .font(.caption).symbolRenderingMode(.monochrome).foregroundStyle(.secondary)
                }

                if prefill == nil {
                    Section("Demo") {
                        Button {
                            loadDemoFixture()
                        } label: {
                            Label("Try a sample report", systemImage: "message.badge.waveform")
                                .symbolRenderingMode(.monochrome)
                                .foregroundStyle(.green)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .tint(.green)
                        .buttonStyle(CapturePressStyle())
                        .accessibilityIdentifier("capture-sample-report-button")

                        Text("Loads bundled synthetic evidence through the same extraction and review path.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Add update")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(phase == .processing ? "Reading…" : "Review") { Task { await submit() } }
                        .disabled(!canSubmit || phase == .processing)
                        .tint(.green)
                        .accessibilityIdentifier("capture-review-button")
                }
            }
            .interactiveDismissDisabled(phase == .processing)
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
                if phase == .processing, let theaterSource {
                    ExtractionTheaterView(source: theaterSource, stage: theaterStage)
                        .transition(.opacity)
                }
            }
        }
    }

    private var canSubmit: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || imageData != nil }

    @MainActor
    private func submit() async {
        guard let farm = farms.first else { errorMessage = "Add a farm before capturing an update."; return }
        errorMessage = nil
        let now = Date()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let recognizedCrop = cropRecognition(in: trimmed)
        theaterSource = ExtractionTheaterSource(
            text: trimmed,
            imageData: imageData,
            cropName: prefill?.cropName ?? recognizedCrop?.name,
            cropSourceText: prefill == nil ? recognizedCrop?.sourceText : nil
        )
        theaterStage = .scanning
        withAnimation(.easeOut(duration: 0.18)) { phase = .processing }
        let evidence = SourceEvidence(
            kind: imageData == nil ? .text : (trimmed.isEmpty ? .image : .screenshot),
            channel: .app,
            rawText: trimmed.isEmpty ? nil : trimmed,
            imageData: imageData,
            capturedAt: now,
            receivedAt: now,
            contentFingerprint: fingerprint(text: trimmed, imageData: imageData)
        )
        modelContext.insert(evidence)
        do {
            try modelContext.save()
            let orderedCrops = crops
                .filter { $0.farmID == farm.id }
                .sorted { $0.type.presentationOrder < $1.type.presentationOrder }
            let destination = ExtractionDestination(
                farmID: farm.id,
                farmName: farm.name,
                crops: orderedCrops.map { ($0.id, $0.name, $0.type, $0.displayBlockLabel) }
            )
            async let extractionOutcome = ExtractionService.shared.extract(
                ExtractionInput(text: trimmed, imageData: imageData, imageMIMEType: "image/jpeg", capturedAt: now),
                destination: destination
            )
            await playTheaterSequence()
            let outcome = await extractionOutcome
            guard !outcome.proposals.isEmpty else { throw ExtractionServiceError.invalidResponse }
            let drafts = outcome.proposals.map { proposal in
                ExtractionDraft(
                    evidence: evidence,
                    proposedFarmID: proposal.farmID,
                    proposedCropID: prefill?.cropID ?? proposal.cropID,
                    proposedActivityType: prefill?.activityType ?? proposal.activityType,
                    proposedDate: proposal.date,
                    proposedQuantity: proposal.quantity,
                    proposedUnit: proposal.unit,
                    proposedPricePerUnit: proposal.pricePerUnit,
                    proposedTotalValue: proposal.totalValue,
                    proposedNotes: proposal.notes,
                    confidence: proposal.confidence,
                    modelUsed: outcome.model
                )
            }
            for draft in drafts { modelContext.insert(draft) }
            try modelContext.save()
            onDraftReady(drafts[0])
        } catch {
            let draft = ExtractionDraft.manualFallback(evidence: evidence, failureMessage: error.localizedDescription)
            modelContext.insert(draft)
            try? modelContext.save()
            onDraftReady(draft)
        }
    }

    @MainActor
    private func playTheaterSequence() async {
        let pause = reduceMotion ? 340 : 400
        await advanceTheater(to: .quantity, after: pause)
        await advanceTheater(to: .price, after: pause)
        await advanceTheater(to: .crop, after: pause)
        await advanceTheater(to: .assembling, after: pause)
        // Keep the assembled state legible before handing off. If live extraction is
        // still running, its quiet sheen simply continues until the real result arrives.
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 420))
    }

    @MainActor
    private func advanceTheater(to nextStage: ExtractionTheaterStage, after milliseconds: Int) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.14) : .snappy(duration: 0.28, extraBounce: 0)) {
            theaterStage = nextStage
        }
    }

    private func cropRecognition(in sourceText: String) -> (name: String, sourceText: String)? {
        let aliases: [(type: CropType, tokens: [String])] = [
            (.sawit, ["oil palm", "sawit", "tbs"]),
            (.durian, ["durian"]),
            (.kopi, ["arabica coffee", "coffee", "kopi"]),
            (.padi, ["rice", "padi"])
        ]
        for alias in aliases {
            guard let token = alias.tokens.first(where: { sourceText.localizedCaseInsensitiveContains($0) }),
                  let crop = crops.first(where: { $0.type == alias.type }) else { continue }
            return (crop.name, token)
        }
        if let crop = crops.first(where: { sourceText.localizedCaseInsensitiveContains($0.name) }) {
            return (crop.name, crop.name)
        }
        return nil
    }

    private func fingerprint(text: String, imageData: Data?) -> String {
        var data = Data(text.utf8)
        if let imageData { data.append(imageData) }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func loadDemoFixture() {
        if let url = Bundle.main.url(forResource: "whatsapp-kopi-sale", withExtension: "png"),
           let data = try? Data(contentsOf: url) {
            imageData = data
        }
        text = "Jual kopi green bean 198 kg, harga Rp73.000/kg. Pembayaran belum masuk."
        errorMessage = nil
    }

    private enum Phase { case compose, processing }
}

private struct CapturePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
