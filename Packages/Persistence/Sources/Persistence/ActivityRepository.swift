import Domain
import Foundation
import SwiftData

@MainActor
public protocol ActivityRepository {
    func findByID(_ id: UUID) throws(DomainError) -> ActivityEntry
    /// Activities of the local day containing `date`, oldest first.
    func entries(on date: Date) throws(DomainError) -> [ActivityEntry]
    func observeEntries(on date: Date) -> AsyncStream<[ActivityEntry]>
    /// Activities of the local days in `[start, end)`, oldest first (weekly figures).
    func entries(from start: Date, to end: Date) throws(DomainError) -> [ActivityEntry]
    /// RM14: duration and calories must not be negative.
    func create(_ entry: ActivityEntry) throws(DomainError) -> ActivityEntry
    func update(_ entry: ActivityEntry) throws(DomainError) -> ActivityEntry
    func delete(_ id: UUID) throws(DomainError)
}

@MainActor
public final class LocalActivityRepository: ActivityRepository {
    private let context: ModelContext
    private let calendar: Calendar
    /// Called after a successful write with the days it touched (start of day).
    public var onDaysChanged: (@MainActor (Set<Date>) -> Void)?

    public init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
    }

    public func findByID(_ id: UUID) throws(DomainError) -> ActivityEntry {
        try model(id).toDomain()
    }

    public func entries(on date: Date) throws(DomainError) -> [ActivityEntry] {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let descriptor = FetchDescriptor<ActivityEntryModel>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.date)]
        )
        return try context.fetchOrThrow(descriptor).map { $0.toDomain() }
    }

    public func entries(from start: Date, to end: Date) throws(DomainError) -> [ActivityEntry] {
        let from = calendar.startOfDay(for: start)
        let to = calendar.startOfDay(for: end)
        let descriptor = FetchDescriptor<ActivityEntryModel>(
            predicate: #Predicate { $0.date >= from && $0.date < to },
            sortBy: [SortDescriptor(\.date)]
        )
        return try context.fetchOrThrow(descriptor).map { $0.toDomain() }
    }

    public func observeEntries(on date: Date) -> AsyncStream<[ActivityEntry]> {
        observeChanges(owner: self) { try $0.entries(on: date) }
    }

    public func create(_ entry: ActivityEntry) throws(DomainError) -> ActivityEntry {
        try validate(entry)
        // Like a diary line, an activity belongs to a day rather than an instant.
        var stored = entry
        stored.date = calendar.startOfDay(for: entry.date)
        let created = ActivityEntryModel(stored)
        context.insert(created)
        try context.saveOrRollback()
        onDaysChanged?([stored.date])
        return created.toDomain()
    }

    public func update(_ entry: ActivityEntry) throws(DomainError) -> ActivityEntry {
        try validate(entry)
        let record = try model(entry.id)
        let previousDay = record.date
        record.date = calendar.startOfDay(for: entry.date)
        record.name = entry.name
        record.durationMinutes = entry.durationMinutes
        record.caloriesBurned = entry.caloriesBurned
        record.notes = entry.notes
        try context.saveOrRollback()
        onDaysChanged?([previousDay, record.date])
        return record.toDomain()
    }

    public func delete(_ id: UUID) throws(DomainError) {
        let row = try model(id)
        let day = row.date
        context.delete(row)
        try context.saveOrRollback()
        onDaysChanged?([day])
    }

    private func model(_ id: UUID) throws(DomainError) -> ActivityEntryModel {
        let rows = try context.fetchOrThrow(FetchDescriptor<ActivityEntryModel>(predicate: #Predicate { $0.id == id }))
        guard let row = rows.first else { throw .notFound(entity: "ActivityEntry") }
        return row
    }

    private func validate(_ entry: ActivityEntry) throws(DomainError) {
        if case .failure(let error) = assertNonNegative(entry.durationMinutes, field: "duration") { throw error }
        if case .failure(let error) = assertNonNegative(entry.caloriesBurned, field: "caloriesBurned") { throw error }
    }
}
