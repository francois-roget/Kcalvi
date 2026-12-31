import Domain
import Foundation
import SwiftData
import Testing
@testable import Persistence

@MainActor
struct SearchLogRepositoryTests {
    let store: TestStore
    let log: LocalSearchLogRepository

    init() throws {
        store = try TestStore()
        log = LocalSearchLogRepository(context: store.context)
    }

    private let monday = Date(timeIntervalSince1970: 1_798_000_000)

    @Test func `The same empty search is counted once per query, whatever its case and spacing`() throws {
        try log.recordEmpty(query: "Crème  fraîche", at: monday)
        try log.recordEmpty(query: "crème fraîche ", at: monday.addingTimeInterval(86_400))
        let all = try log.allEmpty()
        #expect(all.count == 1)
        #expect(all[0].query == "crème fraîche")
        #expect(all[0].count == 2)
        #expect(all[0].firstSeen == monday)
        #expect(all[0].lastSeen == monday.addingTimeInterval(86_400))
    }

    @Test func `The most frequent query comes first`() throws {
        try log.recordEmpty(query: "stoemp", at: monday)
        try log.recordEmpty(query: "pistolet", at: monday)
        try log.recordEmpty(query: "pistolet", at: monday)
        #expect(try log.allEmpty().map(\.query) == ["pistolet", "stoemp"])
    }

    @Test func `A query not worth keeping is ignored`() throws {
        try log.recordEmpty(query: "a", at: monday)
        try log.recordEmpty(query: "  ", at: monday)
        #expect(try log.allEmpty().isEmpty)
    }

    @Test func `Clearing empties the log`() throws {
        try log.recordEmpty(query: "skyr", at: monday)
        try log.clearEmpty()
        #expect(try log.allEmpty().isEmpty)
    }

    @Test func `Erasing all data also erases the log`() throws {
        try log.recordEmpty(query: "skyr", at: monday)
        try LocalDataRepository(context: store.context).eraseAll()
        #expect(try store.count(EmptySearchModel.self) == 0)
    }

    @Test func `A store written with schema 1 opens with schema 2 and keeps its data`() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "migration-\(UUID().uuidString).store")
        defer { for suffix in ["", "-shm", "-wal"] { try? FileManager.default.trashItem(at: URL(filePath: url.path + suffix), resultingItemURL: nil) } }
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: SchemaV1.self), configurations: ModelConfiguration(url: url))
            let foods = LocalFoodRepository(context: old.mainContext)
            _ = try foods.create(makeFood(name: "Riz ancien"))
        }
        let container = try PersistenceStack.makeContainer(configuration: ModelConfiguration(url: url))
        let foods = LocalFoodRepository(context: container.mainContext)
        #expect(try foods.search("Riz ancien").count == 1)
        try LocalSearchLogRepository(context: container.mainContext).recordEmpty(query: "skyr", at: monday)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<EmptySearchModel>()) == 1)
    }
}
