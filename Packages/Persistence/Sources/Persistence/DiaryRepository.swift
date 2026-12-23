import Domain
import Foundation
import SwiftData

@MainActor
public protocol DiaryRepository {
    func findByID(_ id: UUID) throws(DomainError) -> DiaryEntry
    /// Entries of the local day containing `date`, ordered by creation.
    func entries(on date: Date) throws(DomainError) -> [DiaryEntry]
    func observeEntries(on date: Date) -> AsyncStream<[DiaryEntry]>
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

    public func observeEntries(on date: Date) -> AsyncStream<[DiaryEntry]> {
        observeChanges(owner: self) { try $0.entries(on: date) }
    }

    public func create(_ entry: DiaryEntry) throws(DomainError) -> DiaryEntry {
        try validate(entry)
        // An entry belongs to a day, not an instant: normalize at the single write path.
        let created = DiaryEntryModel(entry, date: calendar.startOfDay(for: entry.date))
        context.insert(created)
        try context.saveOrRollback()
        return created.toDomain()
    }

    public func update(_ entry: DiaryEntry) throws(DomainError) -> DiaryEntry {
        try validate(entry)
        let record = try model(entry.id)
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
        return record.toDomain()
    }

    public func delete(_ id: UUID) throws(DomainError) {
        context.delete(try model(id))
        try context.saveOrRollback()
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
