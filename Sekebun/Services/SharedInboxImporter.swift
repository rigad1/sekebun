import CryptoKit
import Foundation
import SwiftData

@MainActor
enum SharedInboxImporter {
    typealias Extractor = (ExtractionInput, ExtractionDestination) async -> ExtractionOutcome
    typealias Consumer = (SharedInboxPayload) throws -> Void

    private static var isImporting = false
    private static var rerunRequested = false
    private static var rerunActiveFarmID: UUID?

    static func importPending(in context: ModelContext, activeFarmID: UUID?) async {
        if isImporting {
            rerunRequested = true
            rerunActiveFarmID = activeFarmID
            return
        }

        isImporting = true
        defer { isImporting = false }

        var farmIDForPass = activeFarmID
        repeat {
            rerunRequested = false
            guard let payloads = try? ShareInboxStore.pending(), !payloads.isEmpty else { break }
            await importPayloads(
                payloads,
                in: context,
                activeFarmID: farmIDForPass,
                extractor: { input, destination in
                    await ExtractionService.shared.extract(input, destination: destination)
                },
                consume: ShareInboxStore.consume
            )
            if rerunRequested {
                farmIDForPass = rerunActiveFarmID
            }
        } while rerunRequested
    }

    static func importPayloads(
        _ payloads: [SharedInboxPayload],
        in context: ModelContext,
        activeFarmID: UUID?,
        extractor: @escaping Extractor,
        consume: @escaping Consumer
    ) async {
        let farms = (try? context.fetch(FetchDescriptor<Farm>())) ?? []
        let crops = (try? context.fetch(FetchDescriptor<Crop>())) ?? []
        let destination = FarmRouting.destination(
            activeFarmID: activeFarmID,
            farms: farms,
            crops: crops
        )
        await importPayloads(
            payloads,
            in: context,
            destination: destination,
            extractor: extractor,
            consume: consume
        )
    }

    private static func importPayloads(
        _ payloads: [SharedInboxPayload],
        in context: ModelContext,
        destination: ExtractionDestination?,
        extractor: Extractor,
        consume: Consumer
    ) async {
        let existingEvidence = (try? context.fetch(FetchDescriptor<SourceEvidence>())) ?? []
        var importedEvidenceIDs = Set(existingEvidence.map(\.id))
        var evidenceByID = Dictionary(uniqueKeysWithValues: existingEvidence.map { ($0.id, $0) })
        var draftEvidenceIDs = Set(((try? context.fetch(FetchDescriptor<ExtractionDraft>())) ?? []).map(\.evidenceID))

        for payload in payloads {
            if importedEvidenceIDs.contains(payload.id), draftEvidenceIDs.contains(payload.id) {
                try? consume(payload)
                continue
            }

            let text = payload.envelope.rawText ?? ""
            let evidence: SourceEvidence
            if let savedEvidence = evidenceByID[payload.id] {
                evidence = savedEvidence
            } else {
                evidence = SourceEvidence(
                    id: payload.id,
                    kind: payload.imageData == nil ? .text : (text.isEmpty ? .image : .screenshot),
                    channel: .shareExtension,
                    rawText: text.isEmpty ? nil : text,
                    imageData: payload.imageData,
                    capturedAt: payload.envelope.createdAt,
                    receivedAt: Date(),
                    contentFingerprint: fingerprint(text: text, imageData: payload.imageData)
                )
                context.insert(evidence)
                // The source is committed before any extraction attempt. A save
                // failure leaves the share payload untouched for a later retry.
                do {
                    try context.save()
                    importedEvidenceIDs.insert(payload.id)
                    evidenceByID[payload.id] = evidence
                } catch {
                    context.rollback()
                    continue
                }
            }

            let fingerprint = evidence.contentFingerprint
            // A source may have been saved just before a process interruption
            // or a later draft-save failure. Recovery must still apply the
            // semantic-duplicate rule rather than extracting that source.
            let duplicateOriginal = evidenceByID.values
                .filter { $0.id != evidence.id && $0.contentFingerprint == fingerprint }
                .min { $0.receivedAt < $1.receivedAt }
            if let original = duplicateOriginal {
                let duplicate = ExtractionDraft(
                    evidence: evidence,
                    status: .duplicate,
                    confidence: .manual,
                    failureMessage: nil
                )
                duplicate.duplicateOfEvidenceID = original.id
                context.insert(duplicate)
                do {
                    try context.save()
                    importedEvidenceIDs.insert(payload.id)
                    draftEvidenceIDs.insert(payload.id)
                    try consume(payload)
                } catch {
                    context.rollback()
                }
                continue
            }

            if let destination {
                let input = ExtractionInput(
                    text: text,
                    imageData: payload.imageData,
                    imageMIMEType: "image/jpeg",
                    capturedAt: payload.envelope.createdAt
                )
                let outcome = await extractor(input, destination)
                if outcome.proposals.isEmpty {
                    context.insert(ExtractionDraft.manualFallback(
                        evidence: evidence,
                        failureMessage: ExtractionServiceError.invalidResponse.localizedDescription
                    ))
                } else {
                    for proposal in outcome.proposals {
                        let draft = ExtractionDraft(
                            evidence: evidence,
                            proposedFarmID: proposal.farmID,
                            proposedCropID: proposal.cropID,
                            proposedBlockID: proposal.blockID,
                            proposedActivityType: proposal.activityType,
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
                        context.insert(draft)
                    }
                }
            } else {
                context.insert(
                    ExtractionDraft.manualFallback(
                        evidence: evidence,
                        failureMessage: "Choose an active farm before assigning this shared evidence."
                    )
                )
            }

            do {
                try context.save()
                importedEvidenceIDs.insert(payload.id)
                draftEvidenceIDs.insert(payload.id)
                try consume(payload)
            } catch {
                context.rollback()
            }
        }
    }

    /// A retry is owner-triggered, keeps the same immutable source, and needs
    /// an explicit current destination. It never creates an Activity.
    static func retry(
        draft: ExtractionDraft,
        in context: ModelContext,
        activeFarmID: UUID?,
        extractor: @escaping Extractor
    ) async {
        guard draft.status == .failed, let evidence = draft.evidence else { return }
        let farms = (try? context.fetch(FetchDescriptor<Farm>())) ?? []
        let crops = (try? context.fetch(FetchDescriptor<Crop>())) ?? []
        guard let destination = FarmRouting.destination(activeFarmID: activeFarmID, farms: farms, crops: crops) else {
            draft.recordFailure("Choose an active farm before trying again.")
            try? context.save()
            return
        }
        let outcome = await extractor(
            ExtractionInput(
                text: evidence.rawText ?? "",
                imageData: evidence.imageData,
                imageMIMEType: "image/jpeg",
                capturedAt: evidence.capturedAt
            ),
            destination
        )
        guard let proposal = outcome.proposals.first else {
            draft.recordFailure(ExtractionServiceError.invalidResponse.localizedDescription)
            try? context.save()
            return
        }
        draft.recordProposal(proposal, outcome: outcome)
        do { try context.save() } catch { context.rollback() }
    }

    private static func fingerprint(text: String, imageData: Data?) -> String {
        var data = Data(text.utf8)
        if let imageData { data.append(imageData) }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
