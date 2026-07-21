import CryptoKit
import Foundation
import SwiftData

@MainActor
enum SharedInboxImporter {
    static func importPending(in context: ModelContext) async {
        guard let payloads = try? ShareInboxStore.pending(), !payloads.isEmpty else { return }
        guard let farm = try? context.fetch(FetchDescriptor<Farm>()).first else { return }
        let crops = (try? context.fetch(FetchDescriptor<Crop>())) ?? []
        let destination = ExtractionDestination(
            farmID: farm.id,
            farmName: farm.name,
            crops: crops.filter { $0.farmID == farm.id }.map {
                ($0.id, $0.name, $0.type, $0.blockLabel)
            }
        )

        for payload in payloads {
            let evidenceID = payload.id
            let duplicate = try? context.fetch(
                FetchDescriptor<SourceEvidence>(
                    predicate: #Predicate<SourceEvidence> { $0.id == evidenceID }
                )
            ).first
            if duplicate != nil {
                try? ShareInboxStore.consume(payload)
                continue
            }

            let text = payload.envelope.rawText ?? ""
            let evidence = SourceEvidence(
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

            let outcome = await ExtractionService.shared.extract(
                ExtractionInput(
                    text: text,
                    imageData: payload.imageData,
                    imageMIMEType: "image/jpeg",
                    capturedAt: payload.envelope.createdAt
                ),
                destination: destination
            )
            for proposal in outcome.proposals {
                context.insert(
                    ExtractionDraft(
                        evidence: evidence,
                        proposedFarmID: proposal.farmID,
                        proposedCropID: proposal.cropID,
                        proposedActivityType: proposal.activityType,
                        proposedDate: proposal.date,
                        proposedQuantity: proposal.quantity,
                        proposedUnit: proposal.unit,
                        proposedPricePerUnit: proposal.pricePerUnit,
                        proposedTotalValue: proposal.totalValue,
                        proposedNotes: proposal.notes,
                        confidence: proposal.confidence,
                        modelUsed: outcome.model
                    )
                )
            }

            do {
                try context.save()
                try ShareInboxStore.consume(payload)
            } catch {
                context.rollback()
            }
        }
    }

    private static func fingerprint(text: String, imageData: Data?) -> String {
        var data = Data(text.utf8)
        if let imageData { data.append(imageData) }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
