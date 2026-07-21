import Foundation

struct ExtractionInput: Sendable {
    let text: String
    let imageData: Data?
    let imageMIMEType: String
    let capturedAt: Date
}

struct ExtractionDestination: Sendable {
    let farmID: UUID
    let farmName: String
    let crops: [(id: UUID, name: String, type: CropType, block: String)]
}

struct ExtractionProposal: Sendable, Identifiable {
    let id = UUID()
    var farmID: UUID?
    var cropID: UUID?
    var activityType: ActivityType?
    var date: Date?
    var quantity: Double?
    var unit: String?
    var pricePerUnit: Int?
    var totalValue: Int?
    var notes: String
    var confidence: ExtractionConfidence
    var observedFields: Set<String>
    var inferredFields: Set<String>
}

struct ExtractionOutcome: Sendable {
    enum Mode: Sendable { case live, deterministicDemo }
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
            // Evidence is already persisted by CaptureFlowView. A deterministic proposal
            // keeps the demo reviewable without ever creating an Activity automatically.
            return Self.fallback(input, destination: destination)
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
        return """
        Extract source-faithful farm activities for Sekebun. Return only the strict schema.
        Never invent quantities, prices, dates, or destination IDs. Use null when absent.
        Allowed farm: id=\(destination.farmID.uuidString), name=\(destination.farmName)
        Allowed crops:\n\(crops)
        Indonesian terms: TBS=sawit fresh fruit bunch; jual=sell; panen=harvest; pupuk=fertilize; semprot=spray; pangkas=trim; beli=buyInput. Convert ton to kg ×1000 and sak to sacks. "kemarin" is the day before \(input.capturedAt.formatted(.iso8601)).
        observed_fields are values explicitly visible in text/image. inferred_fields are normalized or context-resolved values. A field cannot be in both.
        Source text: \(input.text.isEmpty ? "(image only)" : input.text)
        """
    }

    private static func fallback(_ input: ExtractionInput, destination: ExtractionDestination) -> ExtractionOutcome {
        let lower = input.text.lowercased()
        let sawit = destination.crops.first { $0.type == .sawit }
        let exactSale = lower.contains("1,2 ton") && lower.contains("2.400")
        let demoCoffeeSale = lower.contains("198 kg") && lower.contains("73.000")
        let type: ActivityType = lower.contains("jual") || lower.contains("sold") ? .sell :
            lower.contains("panen") ? .harvest : lower.contains("pupuk") ? .fertilize :
            lower.contains("semprot") ? .spray : .observation
        let crop = exactSale ? sawit : destination.crops.first { lower.contains($0.type.rawValue) || lower.contains($0.name.lowercased()) }
        let date = lower.contains("kemarin") ? Calendar.current.date(byAdding: .day, value: -1, to: input.capturedAt) : input.capturedAt
        let proposal = ExtractionProposal(
            farmID: destination.farmID,
            cropID: crop?.id,
            activityType: type,
            date: date,
            quantity: exactSale ? 1_200 : (demoCoffeeSale ? 198 : nil),
            unit: (exactSale || demoCoffeeSale) ? "kg" : nil,
            pricePerUnit: exactSale ? 2_400 : (demoCoffeeSale ? 73_000 : nil),
            totalValue: exactSale ? 2_880_000 : (demoCoffeeSale ? 14_454_000 : nil),
            notes: input.text.isEmpty ? "Image evidence — check every field before confirming." : input.text,
            confidence: (exactSale || demoCoffeeSale) ? .high : .low,
            observedFields: (exactSale || demoCoffeeSale) ? ["quantity", "unit", "price_per_unit", "notes"] : ["notes"],
            inferredFields: ["farm", "crop", "activity_type", "date"]
        )
        return ExtractionOutcome(proposals: [proposal], mode: .deterministicDemo, model: "deterministic-demo")
    }

    private static func proposal(from record: ExtractedRecord, destination: ExtractionDestination, defaultDate: Date) -> ExtractionProposal? {
        let farmID = record.farm_id.flatMap(UUID.init(uuidString:))
        guard farmID == nil || farmID == destination.farmID else { return nil }
        let cropID = record.crop_id.flatMap(UUID.init(uuidString:))
        guard cropID == nil || destination.crops.contains(where: { $0.id == cropID }) else { return nil }
        let quantity = record.quantity.map { max(0, $0) }
        let price = record.price_per_unit.map { max(0, $0) }
        let recomputedTotal = (quantity != nil && price != nil) ? Int((quantity! * Double(price!)).rounded()) : record.total_value
        return ExtractionProposal(
            farmID: farmID ?? destination.farmID,
            cropID: cropID,
            activityType: record.activity_type.flatMap(ActivityType.init(rawValue:)),
            date: record.date.flatMap { ISO8601DateFormatter.dateOnly.date(from: $0) } ?? defaultDate,
            quantity: quantity,
            unit: record.unit,
            pricePerUnit: price,
            totalValue: recomputedTotal,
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
                    "farm_id": nullableString, "crop_id": nullableString,
                    "activity_type": ["type": ["string", "null"], "enum": ["sell", "fertilize", "harvest", "spray", "trim", "buyInput", "transferMoney", "observation", NSNull()]],
                    "date": nullableString, "quantity": ["type": ["number", "null"]],
                    "unit": ["type": ["string", "null"], "enum": ["kg", "trees", "ha", "liters", "sacks", NSNull()]],
                    "price_per_unit": ["type": ["integer", "null"]], "total_value": ["type": ["integer", "null"]],
                    "notes": ["type": "string"], "confidence": ["type": "string", "enum": ["high", "medium", "low"]],
                    "observed_fields": ["type": "array", "items": ["type": "string"]],
                    "inferred_fields": ["type": "array", "items": ["type": "string"]]
                ],
                "required": ["farm_id", "crop_id", "activity_type", "date", "quantity", "unit", "price_per_unit", "total_value", "notes", "confidence", "observed_fields", "inferred_fields"]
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
    let farm_id: String?; let crop_id: String?; let activity_type: String?; let date: String?
    let quantity: Double?; let unit: String?; let price_per_unit: Int?; let total_value: Int?
    let notes: String; let confidence: String; let observed_fields: [String]; let inferred_fields: [String]
}

private extension ISO8601DateFormatter {
    static let dateOnly: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()
}
