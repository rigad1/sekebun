import Foundation

struct SharedInboxEnvelope: Codable, Identifiable, Sendable {
    let id: UUID
    let rawText: String?
    let imageFilename: String?
    let createdAt: Date
}

struct SharedInboxPayload: Identifiable, Sendable {
    let envelope: SharedInboxEnvelope
    let imageData: Data?

    var id: UUID { envelope.id }
}

enum ShareInboxStore {
    static let appGroupID = "group.com.example.sekebun"

    static func enqueue(text: String?, imageData: Data?) throws -> UUID {
        let id = UUID()
        let directory = try inboxDirectory()
        let imageFilename = imageData == nil ? nil : "\(id.uuidString).image"

        if let imageData, let imageFilename {
            try imageData.write(to: directory.appendingPathComponent(imageFilename), options: .atomic)
        }

        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let envelope = SharedInboxEnvelope(
            id: id,
            rawText: trimmed?.isEmpty == false ? trimmed : nil,
            imageFilename: imageFilename,
            createdAt: Date()
        )
        let data = try JSONEncoder.shared.encode(envelope)
        try data.write(to: directory.appendingPathComponent("\(id.uuidString).json"), options: .atomic)
        return id
    }

    static func pending() throws -> [SharedInboxPayload] {
        let directory = try inboxDirectory()
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )
        return try urls
            .filter { $0.pathExtension == "json" }
            .compactMap { url in
                let envelope = try JSONDecoder.shared.decode(
                    SharedInboxEnvelope.self,
                    from: Data(contentsOf: url)
                )
                let imageData = envelope.imageFilename.flatMap {
                    try? Data(contentsOf: directory.appendingPathComponent($0))
                }
                guard envelope.rawText != nil || imageData != nil else { return nil }
                return SharedInboxPayload(envelope: envelope, imageData: imageData)
            }
            .sorted { $0.envelope.createdAt < $1.envelope.createdAt }
    }

    static func consume(_ payload: SharedInboxPayload) throws {
        let directory = try inboxDirectory()
        let jsonURL = directory.appendingPathComponent("\(payload.id.uuidString).json")
        if FileManager.default.fileExists(atPath: jsonURL.path) {
            try FileManager.default.removeItem(at: jsonURL)
        }
        if let filename = payload.envelope.imageFilename {
            let imageURL = directory.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: imageURL.path) {
                try FileManager.default.removeItem(at: imageURL)
            }
        }
    }

    private static func inboxDirectory() throws -> URL {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupID
        ) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let directory = container.appendingPathComponent("PendingShareInbox", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}

private extension JSONEncoder {
    static let shared: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}

private extension JSONDecoder {
    static let shared: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
