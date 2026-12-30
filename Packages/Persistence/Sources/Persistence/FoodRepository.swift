import Domain
import Foundation
import SwiftData

@MainActor
public protocol FoodRepository {
    func findByID(_ id: UUID) throws(DomainError) -> Food
    /// The non-archived food copied from a reference source (`Food.source`, e.g. "ciqual:20047"),
    /// so a reference food is never copied twice. Portions are loaded.
    func findBySource(_ source: String) throws(DomainError) -> Food?
    /// Non-archived foods whose name or brand contains `query` (case and diacritics
    /// insensitive); an empty query returns all of them. Portions are not loaded.
    func search(_ query: String) throws(DomainError) -> [Food]
    /// Emits the current result of `search` now and after every later save.
    func observeSearch(_ query: String) -> AsyncStream<[Food]>
    func create(_ food: Food) throws(DomainError) -> Food
    /// Replaces the stored food with `food`, including a diff of its portions by id so
    /// existing portion ids (referenced by diary lines and ingredients) stay stable.
    func update(_ food: Food) throws(DomainError) -> Food
    func archive(_ id: UUID) throws(DomainError)
    /// RM15: fails with `.foodInUse` while a recipe still references the food.
    func delete(_ id: UUID) throws(DomainError)
}

@MainActor
public final class LocalFoodRepository: FoodRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func findByID(_ id: UUID) throws(DomainError) -> Food {
        try model(id).toDomain()
    }

    public func findBySource(_ source: String) throws(DomainError) -> Food? {
        let descriptor = FetchDescriptor<FoodModel>(
            predicate: #Predicate { !$0.isArchived && $0.source == source }
        )
        return try context.fetchOrThrow(descriptor).first?.toDomain()
    }

    public func search(_ query: String) throws(DomainError) -> [Food] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let predicate: Predicate<FoodModel> =
            trimmed.isEmpty
            ? #Predicate { !$0.isArchived }
            : #Predicate {
                !$0.isArchived
                    && ($0.name.localizedStandardContains(trimmed)
                        || ($0.brand?.localizedStandardContains(trimmed) ?? false))
            }
        let descriptor = FetchDescriptor(predicate: predicate, sortBy: [SortDescriptor(\.name)])
        return try context.fetchOrThrow(descriptor).map { $0.toDomain(includingPortions: false) }
    }

    public func observeSearch(_ query: String) -> AsyncStream<[Food]> {
        observeChanges(owner: self) { try $0.search(query) }
    }

    public func create(_ food: Food) throws(DomainError) -> Food {
        try validate(food)
        let created = FoodModel(food)
        context.insert(created)
        for portion in food.portions {
            let row = FoodPortionModel(portion)
            context.insert(row)
            row.food = created
        }
        try context.saveOrRollback()
        return created.toDomain()
    }

    public func update(_ food: Food) throws(DomainError) -> Food {
        try validate(food)
        let record = try model(food.id)
        record.apply(food)

        let existing = Dictionary(uniqueKeysWithValues: record.portions.map { ($0.id, $0) })
        let keptIDs = Set(food.portions.map(\.id))
        for portion in food.portions {
            if let row = existing[portion.id] {
                row.apply(portion)
            } else {
                let row = FoodPortionModel(portion)
                context.insert(row)
                row.food = record
            }
        }
        for (id, row) in existing where !keptIDs.contains(id) {
            context.delete(row)
        }
        try context.saveOrRollback()
        return record.toDomain()
    }

    public func archive(_ id: UUID) throws(DomainError) {
        let record = try model(id)
        record.isArchived = true
        record.updatedAt = .now
        try context.saveOrRollback()
    }

    public func delete(_ id: UUID) throws(DomainError) {
        let record = try model(id)
        let usages = try context.fetchOrThrow(
            FetchDescriptor<RecipeIngredientModel>(predicate: #Predicate { $0.foodID == id })
        )
        let deletable = checkFoodDeletable(
            foodID: id,
            usages: usages.compactMap { row in
                row.recipe.map { row.toDomain(recipeID: $0.id) }
            }
        )
        if case .failure(let error) = deletable { throw error }
        context.delete(record)  // cascades to the food's portions
        try context.saveOrRollback()
    }

    private func model(_ id: UUID) throws(DomainError) -> FoodModel {
        let rows = try context.fetchOrThrow(FetchDescriptor<FoodModel>(predicate: #Predicate { $0.id == id }))
        guard let row = rows.first else { throw .notFound(entity: "Food") }
        return row
    }

    /// RM14 for every stored value, plus a reference quantity the proportional math can divide by.
    private func validate(_ food: Food) throws(DomainError) {
        for (field, value) in [
            ("calories", food.nutrition.calories), ("protein", food.nutrition.protein),
            ("carbs", food.nutrition.carbs), ("fat", food.nutrition.fat),
        ] {
            if case .failure(let error) = assertNonNegative(value, field: field) { throw error }
        }
        if food.referenceQuantity <= 0 {
            throw .outOfRange(field: "referenceQuantity", min: .leastNonzeroMagnitude, max: .greatestFiniteMagnitude)
        }
    }
}
