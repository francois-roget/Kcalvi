import Domain
import Foundation
import SwiftData

@MainActor
public protocol DiaryRepository {
    func findByID(_ id: UUID) throws(DomainError) -> DiaryEntry
    /// Entries of the local day containing `date`, ordered by creation.
    func entries(on date: Date) throws(DomainError) -> [DiaryEntry]
    func observeEntries(on date: Date) -> AsyncStream<[DiaryEntry]>
    /// Entries of the local days in `[start, end)`, ordered by day then creation (weekly figures).
    func entries(from start: Date, to end: Date) throws(DomainError) -> [DiaryEntry]
    /// F07: the foods and recipes used in the diary, most recently used first, one per item
    /// (a food logged with several portions appears once). Built from history, so it needs
    /// no storage of its own.
    func recentSources(limit: Int) throws(DomainError) -> [DiaryEntrySource]
    /// F29: the local days of `[start, end)` that hold at least one entry, as start-of-day dates.
    func daysWithEntries(from start: Date, to end: Date) throws(DomainError) -> Set<Date>
    /// RM16: persists exactly the nutrition values and label it is given; the caller computes
    /// them (RM02) and this layer never recomputes them from the live food or recipe.
    func create(_ entry: DiaryEntry) throws(DomainError) -> DiaryEntry
    func update(_ entry: DiaryEntry) throws(DomainError) -> DiaryEntry
    func delete(_ id: UUID) throws(DomainError)
}

@MainActor
public final class LocalDiaryRepository: DiaryRepository {
    private let context: ModelContext
    private let calendar: Calendar
    /// Called after a successful write with the days it touched (start of day), so derived data
    /// such as badges can be refreshed from one place instead of at every call site.
    public var onDaysChanged: (@MainActor (Set<Date>) -> Void)?

    public init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
    }

    public func findByID(_ id: UUID) throws(DomainError) -> DiaryEntry {
        try model(id).toDomain()
    }

    public func entries(on date: Date) throws(DomainError) -> [DiaryEntry] {
        // A range rather than an equality on the start of day: a row written at another
        // time of day by some future path still shows up instead of vanishing silently.
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let descriptor = FetchDescriptor<DiaryEntryModel>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        return try context.fetchOrThrow(descriptor).map { $0.toDomain() }
    }

    public func entries(from start: Date, to end: Date) throws(DomainError) -> [DiaryEntry] {
        let from = calendar.startOfDay(for: start)
        let to = calendar.startOfDay(for: end)
        let descriptor = FetchDescriptor<DiaryEntryModel>(
            predicate: #Predicate { $0.date >= from && $0.date < to },
            sortBy: [SortDescriptor(\.date), SortDescriptor(\.createdAt)]
        )
        return try context.fetchOrThrow(descriptor).map { $0.toDomain() }
    }

    public func observeEntries(on date: Date) -> AsyncStream<[DiaryEntry]> {
        observeChanges(owner: self) { try $0.entries(on: date) }
    }

    public func recentSources(limit: Int) throws(DomainError) -> [DiaryEntrySource] {
        guard limit > 0 else { return [] }
        var descriptor = FetchDescriptor<DiaryEntryModel>(
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
        // Duplicates collapse below, so read more rows than `limit` but never the whole history.
        descriptor.fetchLimit = max(limit * 10, 200)
        var seen = Set<UUID>()
        var result: [DiaryEntrySource] = []
        for row in try context.fetchOrThrow(descriptor) {
            let source = row.toDomain().source
            let item: UUID
            switch source {
            case .food(let id, _), .recipe(let id): item = id
            }
            guard seen.insert(item).inserted else { continue }
            result.append(source)
            if result.count == limit { break }
        }
        return result
    }

    public func daysWithEntries(from start: Date, to end: Date) throws(DomainError) -> Set<Date> {
        let descriptor = FetchDescriptor<DiaryEntryModel>(
            predicate: #Predicate { $0.date >= start && $0.date < end }
        )
        return Set(try context.fetchOrThrow(descriptor).map { calendar.startOfDay(for: $0.date) })
    }

    public func create(_ entry: DiaryEntry) throws(DomainError) -> DiaryEntry {
        try validate(entry)
        // An entry belongs to a day, not an instant: normalize at the single write path.
        let created = DiaryEntryModel(entry, date: calendar.startOfDay(for: entry.date))
        context.insert(created)
        try context.saveOrRollback()
        onDaysChanged?([created.date])
        return created.toDomain()
    }

    public func update(_ entry: DiaryEntry) throws(DomainError) -> DiaryEntry {
        try validate(entry)
        let record = try model(entry.id)
        let previousDay = record.date
        record.date = calendar.startOfDay(for: entry.date)  // an entry may move to another day
        record.mealTypeRaw = entry.mealType.rawValue
        record.apply(source: entry.source)
        record.quantity = entry.quantity
        record.unit = entry.unit
        record.calories = entry.nutrition.calories
        record.protein = entry.nutrition.protein
        record.carbs = entry.nutrition.carbs
        record.fat = entry.nutrition.fat
        record.label = entry.label
        record.updatedAt = .now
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

    private func model(_ id: UUID) throws(DomainError) -> DiaryEntryModel {
        let rows = try context.fetchOrThrow(FetchDescriptor<DiaryEntryModel>(predicate: #Predicate { $0.id == id }))
        guard let row = rows.first else { throw .notFound(entity: "DiaryEntry") }
        return row
    }

    private func validate(_ entry: DiaryEntry) throws(DomainError) {
        if case .failure(let error) = assertNonNegative(entry.quantity, field: "quantity") { throw error }
    }
}
