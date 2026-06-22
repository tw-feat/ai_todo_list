import Foundation
import Testing
@testable import TodoRPGCore

struct PersistenceTests {
    @Test func snapshotRoundTripsThroughDisk() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = JSONSnapshotStore(fileURL: directory.appendingPathComponent("snapshot.json"))
        let expected = AppSnapshot(
            tasks: [TodoTask(title: "持久化测试")],
            profile: CharacterProfile(totalXP: 80, coins: 40)
        )

        try await store.save(expected)
        let loaded = try await store.load()
        #expect(loaded == expected)
    }
}
