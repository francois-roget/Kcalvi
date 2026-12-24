import Domain
import Foundation
import SwiftData

@MainActor
public protocol WeightRepository {
    func findByID(_ id: UUID) throws(DomainError) -> WeightEntry
    /// Every weighing, newest first.
    func all() throws(DomainError) -> [WeightEntry]
    /// Emits `all()` now and after every later save.
    func observeAll() -> AsyncStream<[WeightEntry]>
    /// Fails with `.outOfRange` outside 30...300 kg (see `assertValidWeight`).
    func create(_ entry: WeightEntry) throws(DomainError) -> WeightEntry
    func update(_ entry: WeightEntry) throws(DomainError) -> WeightEntry
    func delete(_ id: UUID) throws(DomainError)
}

@MainActor
public final class LocalWeightRepository: WeightRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func findByID(_ id: UUID) throws(DomainError) -> WeightEntry {
        try model(id).toDomain()
    }

    public func all() throws(DomainError) -> [WeightEntry] {
        let descriptor = FetchDescriptor<WeightEntryModel>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try context.fetchOrThrow(descriptor).map { $0.toDomain() }
    }

    public func observeAll() -> AsyncStream<[WeightEntry]> {
        observeChanges(owner: self) { try $0.all() }
    }

    public func create(_ entry: WeightEntry) throws(DomainError) -> WeightEntry {
        try validate(entry)
        let created = WeightEntryModel(entry)
        context.insert(created)
        try context.saveOrRollback()
        return created.toDomain()
    }

    public func update(_ entry: WeightEntry) throws(DomainError) -> WeightEntry {
        try validate(entry)
        let record = try model(entry.id)
        record.date = entry.date
        record.weight = entry.weight
        record.notes = entry.notes
        try context.saveOrRollback()
        return record.toDomain()
    }

    public func delete(_ id: UUID) throws(DomainError) {
        context.delete(try model(id))
        try context.saveOrRollback()
    }

    private func model(_ id: UUID) throws(DomainError) -> WeightEntryModel {
        let rows = try context.fetchOrThrow(FetchDescriptor<WeightEntryModel>(predicate: #Predicate { $0.id == id }))
        guard let row = rows.first else { throw .notFound(entity: "WeightEntry") }
        return row
    }

    private func validate(_ entry: WeightEntry) throws(DomainError) {
        if case .failure(let error) = assertValidWeight(entry.weight) { throw error }
    }
}
