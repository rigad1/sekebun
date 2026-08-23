import Foundation

struct ExtractionInput: Sendable {
    let text: String
    let imageData: Data?
    let imageMIMEType: String
    let capturedAt: Date
}

struct ExtractionDestination: Sendable {
    /// One addressable zone the extractor may route to. The label is the owner's
    /// own wording ("A", "Blok Timur"), which is what field messages actually say.
    struct BlockChoice: Sendable, Equatable {
        let id: UUID
        let cropID: UUID
        let label: String
        let areaHa: Double
    }

    let farmID: UUID
    let farmName: String
    let crops: [(id: UUID, name: String, type: CropType, block: String)]
    var blocks: [BlockChoice] = []

    func blocks(forCrop cropID: UUID) -> [BlockChoice] {
        blocks.filter { $0.cropID == cropID }
    }
}

struct ExtractionProposal: Sendable, Identifiable {
    let id = UUID()
    var farmID: UUID?
    var cropID: UUID?
    var blockID: UUID? = nil
    var activityType: ActivityType?
    var date: Date?
    var quantity: Double?
    var unit: String?
    var pricePerUnit: Int?
    var totalValue: Int?
    var paymentState: PaymentState? = nil
    var costCategory: CostCategory? = nil
    var observationCategory: ObservationCategory? = nil
    var linkedActivityID: UUID? = nil
    var notes: String
    var confidence: ExtractionConfidence
    var observedFields: Set<String>
    var inferredFields: Set<String>
}

struct ExtractionOutcome: Sendable {
    enum Mode: Sendable {
        case live
        case deterministicDemo

        var persistenceValue: String {
            switch self {
            case .live: "live"
            case .deterministicDemo: "deterministic-demo"
            }
        }
    }
    let proposals: [ExtractionProposal]
    let mode: Mode
    let model: String
}

enum ExtractionServiceError: LocalizedError {
    case invalidResponse
    case requestFailed(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse: "OpenAI returned a response Sekebun could not validate."
        case .requestFailed(let status): "OpenAI request failed (HTTP \(status))."
        }
    }
}

actor ExtractionService {
    static let shared = ExtractionService()
    static let model = "gpt-5.6"

    func extract(_ input: ExtractionInput, destination: ExtractionDestination) async -> ExtractionOutcome {
        guard let key = Self.configuredAPIKey else {
            return Self.fallback(input, destination: destination)
        }

        do {
            let proposals = try await liveExtract(input, destination: destination, apiKey: key)
            guard !proposals.isEmpty else { throw ExtractionServiceError.invalidResponse }
            return ExtractionOutcome(proposals: proposals, mode: .live, model: Self.model)
        } catch {
            // With a configured live provider, failure must remain visible and
            // retryable; substituting a demo proposal would hide the failure.
            return ExtractionOutcome(proposals: [], mode: .live, model: Self.model)
        }
    }

    static var isAPIKeyConfigured: Bool { configuredAPIKey != nil }

    private static var configuredAPIKey: String? {
        if let key = OpenAIKeyStore.shared.load() { return key }
        guard let value = Bundle.main.object(forInfoDictionaryKey: "OPENAI_API_KEY") as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("$(") else { return nil }
        return trimmed
    }

    private func liveExtract(
        _ input: ExtractionInput,
        destination: ExtractionDestination,
        apiKey: String
    ) async throws -> [ExtractionProposal] {
        var content: [[String: Any]] = [[
            "type": "input_text",
            "text": Self.prompt(input: input, destination: destination)
        ]]
        if let imageData = input.imageData {
            content.append([
                "type": "input_image",
                "image_url": "data:\(input.imageMIMEType);base64,\(imageData.base64EncodedString())",
                "detail": "high"
            ])
        }

        let body: [String: Any] = [
            "model": Self.model,
            "store": false,
            "input": [["role": "user", "content": content]],
            "text": ["format": [
                "type": "json_schema",
                "name": "sekebun_field_updates",
                "strict": true,
                "schema": Self.responseSchema
            ]]
        ]

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ExtractionServiceError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw ExtractionServiceError.requestFailed(http.statusCode) }

        let envelope = try JSONDecoder().decode(ResponsesEnvelope.self, from: data)
        let contentParts = envelope.output.compactMap(\.content).reduce(into: []) { result, content in
            result.append(contentsOf: content)
        }
        guard let json = contentParts.first(where: { $0.type == "output_text" })?.text,
              let jsonData = json.data(using: .utf8) else {
            throw ExtractionServiceError.invalidResponse
        }
        let records = try JSONDecoder().decode(RecordsEnvelope.self, from: jsonData).records
        return records.compactMap { Self.proposal(from: $0, destination: destination, defaultDate: input.capturedAt) }
    }

    private static func prompt(input: ExtractionInput, destination: ExtractionDestination) -> String {
        let crops = destination.crops.map {
            "\($0.type.rawValue): id=\($0.id.uuidString), name=\($0.name), block=\($0.block)"
        }.joined(separator: "\n")
        let blocks = destination.blocks.isEmpty
            ? "(none defined — always use null for block_id)"
            : destination.blocks.map {
                "id=\($0.id.uuidString), crop_id=\($0.cropID.uuidString), label=\($0.label), area_ha=\($0.areaHa)"
            }.joined(separator: "\n")
        return """
        Extract source-faithful farm activities for Sekebun. Return only the strict schema.
        Never invent quantities, prices, dates, or destination IDs. Use null when absent.
        Allowed farm: id=\(destination.farmID.uuidString), name=\(destination.farmName)
        Allowed crops:\n\(crops)
        Allowed blocks:\n\(blocks)
        Set block_id only when the source names a block that matches a label above ("Blok B" matches label B); the block must belong to the crop you chose. If the source names a zone with no matching label, leave block_id null and keep the wording in notes.
        Indonesian terms: TBS=sawit fresh fruit bunch; jual=sell; panen=harvest; pupuk=fertilize; semprot=spray; pangkas=trim; beli=buyInput; land clearing/buka lahan/tebang=clearLand; tanam/replanting=plant. Convert ton to kg ×1000 and sak to sacks. "kemarin" is the day before \(input.capturedAt.formatted(.iso8601)).
        For clearLand and plant the quantity is an area, so unit must be "ha".
        Set cost_category only on records that spend money (buyInput, fertilize, spray, trim, clearLand, plant); set observation_category only on observation records. Use null when the source does not say.
        For sales, set payment_state only when the source explicitly says unpaid, partially paid, or paid; otherwise use null.
        observed_fields are values explicitly visible in text/image. inferred_fields are normalized or context-resolved values. A field cannot be in both.
        Source text: \(input.text.isEmpty ? "(image only)" : input.text)
        """
    }

    private static func fallback(_ input: ExtractionInput, destination: ExtractionDestination) -> ExtractionOutcome {
        let lower = input.text.lowercased()
        let sawit = destination.crops.first { $0.type == .sawit }
        let exactSale = lower.contains("1,2 ton") && lower.contains("2.400")
        let samplePalmSale = (lower.contains("1,850 kg") || lower.contains("1.850 kg"))
            && lower.contains("2.350")
        let matchedSale: (quantity: Double, pricePerUnit: Int)? = exactSale
            ? (1_200, 2_400)
            : (samplePalmSale ? (1_850, 2_350) : nil)
        let type: ActivityType = lower.contains("jual") || lower.contains("sold") ? .sell :
            lower.contains("panen") ? .harvest : lower.contains("pupuk") ? .fertilize :
            lower.contains("semprot") ? .spray :
            isLandClearing(lower) ? .clearLand : isPlanting(lower) ? .plant : .observation
        let crop = matchedSale != nil ? sawit : destination.crops.first {
            lower.contains($0.type.rawValue) || lower.contains($0.name.lowercased())
        }
        // Land work names a zone far more often than it names a crop, so a matched
        // block is allowed to supply the crop it belongs to — never the reverse.
        let block = crop.flatMap { matchedBlock(in: lower, among: destination.blocks(forCrop: $0.id)) }
            ?? (crop == nil ? matchedBlock(in: lower, among: destination.blocks) : nil)
        let resolvedCropID = crop?.id ?? block?.cropID
        let landArea = type.measuresLandArea ? hectares(in: input.text) : nil
        let date = lower.contains("kemarin") ? Calendar.current.date(byAdding: .day, value: -1, to: input.capturedAt) : input.capturedAt

        // Categories are read from the owner's own wording where it is unambiguous,
        // and stay null otherwise. They are always marked inferred, so Review shows
        // them as proposed rather than as something the source said.
        let costCategory = Activity.carriesCost(type)
            ? CostCategory.inferred(from: type, notes: input.text)
            : nil
        let observationCategory = type == .observation
            ? ObservationCategory.inferred(from: input.text)
            : nil

        var observed: Set<String> = matchedSale == nil ? ["notes"] : ["quantity", "unit", "price_per_unit", "notes"]
        var inferred: Set<String> = ["farm", "crop", "activity_type", "date"]
        if landArea != nil { observed.insert("quantity"); inferred.insert("unit") }
        if block != nil { observed.insert("block") }
        if costCategory != nil { inferred.insert("cost_category") }
        if observationCategory != nil { inferred.insert("observation_category") }

        let proposal = ExtractionProposal(
            farmID: destination.farmID,
            cropID: resolvedCropID,
            blockID: block?.id,
            activityType: type,
            date: date,
            quantity: matchedSale?.quantity ?? landArea,
            unit: matchedSale != nil ? "kg" : (landArea != nil ? "ha" : nil),
            pricePerUnit: matchedSale?.pricePerUnit,
            totalValue: matchedSale.map { Int($0.quantity * Double($0.pricePerUnit)) },
            paymentState: type == .sell ? PaymentState.inferred(from: input.text) : nil,
            costCategory: costCategory,
            observationCategory: observationCategory,
            notes: input.text.isEmpty ? "Image evidence — check every field before confirming." : input.text,
            confidence: matchedSale == nil ? .low : .high,
            observedFields: observed,
            inferredFields: inferred.subtracting(observed)
        )
        return ExtractionOutcome(proposals: [proposal], mode: .deterministicDemo, model: "deterministic-demo")
    }

    private static func isLandClearing(_ lower: String) -> Bool {
        ["land clearing", "landclearing", "buka lahan", "bukaan lahan", "clearing", "tebang"]
            .contains { lower.contains($0) }
    }

    private static func isPlanting(_ lower: String) -> Bool {
        ["tanam ulang", "replant", "penanaman", "tanam "].contains { lower.contains($0) }
            || lower.hasSuffix("tanam")
    }

    /// Matches a block by its own label, requiring a word boundary so "A" does not
    /// match every word containing the letter. Ambiguity resolves to no block.
    private static func matchedBlock(
        in lower: String,
        among blocks: [ExtractionDestination.BlockChoice]
    ) -> ExtractionDestination.BlockChoice? {
        let tokens = Set(
            lower
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
        )
        let matches = blocks.filter { block in
            let label = block.label.lowercased()
            if tokens.contains(label) { return true }
            // "blok b" / "block b" — the label follows the zone word.
            for keyword in ["blok", "block"] where lower.contains("\(keyword) \(label)") {
                return true
            }
            return false
        }
        return matches.count == 1 ? matches.first : nil
    }

    /// Reads an explicit hectare figure. Nothing is guessed: without a unit word
    /// the quantity stays unrecorded rather than becoming a wrong area.
    private static func hectares(in text: String) -> Double? {
        let lower = text.lowercased()
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(hektar|hektare|hectares|hectare|ha)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
              let range = Range(match.range(at: 1), in: lower)
        else { return nil }
        let numeric = lower[range].replacingOccurrences(of: ",", with: ".")
        return Double(numeric).map { max(0, $0) }
    }

    private static func proposal(from record: ExtractedRecord, destination: ExtractionDestination, defaultDate: Date) -> ExtractionProposal? {
        let farmID = record.farm_id.flatMap(UUID.init(uuidString:))
        guard farmID == nil || farmID == destination.farmID else { return nil }
        let cropID = record.crop_id.flatMap(UUID.init(uuidString:))
        guard cropID == nil || destination.crops.contains(where: { $0.id == cropID }) else { return nil }
        // A block the model invented, or one belonging to another crop, is dropped
        // rather than routed: the wording survives in notes, the destination stays
        // unassigned, and Review can repair it.
        let blockID = record.block_id
            .flatMap(UUID.init(uuidString:))
            .flatMap { candidate -> UUID? in
                guard let cropID,
                      destination.blocks.contains(where: { $0.id == candidate && $0.cropID == cropID })
                else { return nil }
                return candidate
            }
        let quantity = record.quantity.map { max(0, $0) }
        let price = record.price_per_unit.map { max(0, $0) }
        let recomputedTotal = (quantity != nil && price != nil) ? Int((quantity! * Double(price!)).rounded()) : record.total_value
        return ExtractionProposal(
            farmID: farmID ?? destination.farmID,
            cropID: cropID,
            blockID: blockID,
            activityType: record.activity_type.flatMap(ActivityType.init(rawValue:)),
            date: record.date.flatMap { ISO8601DateFormatter.dateOnly.date(from: $0) } ?? defaultDate,
            quantity: quantity,
            unit: record.unit,
            pricePerUnit: price,
            totalValue: recomputedTotal,
            paymentState: record.payment_state.flatMap(PaymentState.init(rawValue:)),
            costCategory: record.cost_category.flatMap(CostCategory.init(rawValue:)),
            observationCategory: record.observation_category.flatMap(ObservationCategory.init(rawValue:)),
            notes: record.notes,
            confidence: ExtractionConfidence(rawValue: record.confidence) ?? .low,
            observedFields: Set(record.observed_fields),
            inferredFields: Set(record.inferred_fields)
        )
    }

    private static let responseSchema: [String: Any] = [
        "type": "object", "additionalProperties": false,
        "properties": ["records": [
            "type": "array", "items": [
                "type": "object", "additionalProperties": false,
                "properties": [
                    "farm_id": nullableString, "crop_id": nullableString, "block_id": nullableString,
                    "activity_type": ["type": ["string", "null"], "enum": ["sell", "fertilize", "harvest", "spray", "trim", "buyInput", "transferMoney", "observation", "clearLand", "plant", NSNull()]],
                    "date": nullableString, "quantity": ["type": ["number", "null"]],
                    "unit": ["type": ["string", "null"], "enum": ["kg", "trees", "ha", "liters", "sacks", NSNull()]],
                    "price_per_unit": ["type": ["integer", "null"]], "total_value": ["type": ["integer", "null"]],
                    "payment_state": ["type": ["string", "null"], "enum": ["unpaid", "partiallyPaid", "paid", NSNull()]],
                    "cost_category": ["type": ["string", "null"], "enum": ["fertilizer", "labor", "treatment", "fuel", "equipment", "transport", "misc", NSNull()]],
                    "observation_category": ["type": ["string", "null"], "enum": ["pest", "disease", "rain", "growth", "irrigation", "general", NSNull()]],
                    "notes": ["type": "string"], "confidence": ["type": "string", "enum": ["high", "medium", "low"]],
                    "observed_fields": ["type": "array", "items": ["type": "string"]],
                    "inferred_fields": ["type": "array", "items": ["type": "string"]]
                ],
                "required": ["farm_id", "crop_id", "block_id", "activity_type", "date", "quantity", "unit", "price_per_unit", "total_value", "payment_state", "cost_category", "observation_category", "notes", "confidence", "observed_fields", "inferred_fields"]
            ]
        ]], "required": ["records"]
    ]

    private static let nullableString: [String: Any] = ["type": ["string", "null"]]
}

private struct ResponsesEnvelope: Decodable {
    struct Output: Decodable { let content: [Content]? }
    struct Content: Decodable { let type: String; let text: String? }
    let output: [Output]
}

private struct RecordsEnvelope: Decodable { let records: [ExtractedRecord] }
private struct ExtractedRecord: Decodable {
    let farm_id: String?; let crop_id: String?; let block_id: String?
    let activity_type: String?; let date: String?
    let quantity: Double?; let unit: String?; let price_per_unit: Int?; let total_value: Int?
    let payment_state: String?
    let cost_category: String?; let observation_category: String?
    let notes: String; let confidence: String; let observed_fields: [String]; let inferred_fields: [String]
}

private extension ISO8601DateFormatter {
    static let dateOnly: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()
}
