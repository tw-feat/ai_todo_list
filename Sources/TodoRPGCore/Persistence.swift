import Foundation

public protocol SnapshotPersisting: Sendable {
    func load(default defaultValue: AppSnapshot) async throws -> AppSnapshot
    func save(_ snapshot: AppSnapshot) async throws
}

public enum SnapshotStoreError: LocalizedError {
    case unsupportedSchema(Int)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedSchema(version): "数据版本 \(version) 暂不受支持。"
        }
    }
}

public actor JSONSnapshotStore: SnapshotPersisting {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .deferredToDate
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        self.decoder = decoder
    }

    public func load(default defaultValue: AppSnapshot = .seeded()) async throws -> AppSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return defaultValue }
        let data = try Data(contentsOf: fileURL)
        let snapshot = try decoder.decode(AppSnapshot.self, from: data)
        guard snapshot.schemaVersion == 1 else {
            throw SnapshotStoreError.unsupportedSchema(snapshot.schemaVersion)
        }
        return snapshot
    }

    public func save(_ snapshot: AppSnapshot) async throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
    }
}
