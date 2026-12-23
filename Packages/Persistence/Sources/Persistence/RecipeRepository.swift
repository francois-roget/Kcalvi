import Domain
import Foundation
import SwiftData

@MainActor
public protocol RecipeRepository {
    func findByID(_ id: UUID) throws(DomainError) -> Recipe
    func ingredients(of recipeID: UUID) throws(DomainError) -> [RecipeIngredient]
    /// Non-archived recipes whose name contains `query`; empty returns all of them.
    func search(_ query: String) throws(DomainError) -> [Recipe]
    func observeSearch(_ query: String) -> AsyncStream<[Recipe]>
    func create(_ recipe: Recipe, ingredients: [RecipeIngredient]) throws(DomainError) -> Recipe
    /// Replaces the recipe; `ingredients: nil` leaves them untouched, otherwise they are
    /// diffed by id (so ids referenced elsewhere stay stable).
    func update(_ recipe: Recipe, ingredients: [RecipeIngredient]?) throws(DomainError) -> Recipe
    func archive(_ id: UUID) throws(DomainError)
    func delete(_ id: UUID) throws(DomainError)
    /// Every ingredient row that references `foodID` (RM15 usage lookup).
    func usages(ofFood foodID: UUID) throws(DomainError) -> [RecipeIngredient]
    /// Per-portion calories for a batch of recipes, in two fetches total rather than two per
    /// recipe (used by the library list).
    func caloriesPerPortion(for recipes: [Recipe]) throws(DomainError) -> [UUID: Double]
}

@MainActor
public final class LocalRecipeRepository: RecipeRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func findByID(_ id: UUID) throws(DomainError) -> Recipe {
        try model(id).toDomain()
    }

    public func ingredients(of recipeID: UUID) throws(DomainError) -> [RecipeIngredient] {
        try model(recipeID).ingredients.map { $0.toDomain(recipeID: recipeID) }
    }

    public func search(_ query: String) throws(DomainError) -> [Recipe] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let predicate: Predicate<RecipeModel> =
            trimmed.isEmpty
            ? #Predicate { !$0.isArchived }
            : #Predicate { !$0.isArchived && $0.name.localizedStandardContains(trimmed) }
        let descriptor = FetchDescriptor(predicate: predicate, sortBy: [SortDescriptor(\.name)])
        return try context.fetchOrThrow(descriptor).map { $0.toDomain() }
    }

    public func observeSearch(_ query: String) -> AsyncStream<[Recipe]> {
        observeChanges(owner: self) { try $0.search(query) }
    }

    public func create(_ recipe: Recipe, ingredients: [RecipeIngredient]) throws(DomainError) -> Recipe {
        try validate(recipe, ingredients)
        let created = RecipeModel(recipe)
        context.insert(created)
        for ingredient in ingredients {
            let row = RecipeIngredientModel(ingredient)
            context.insert(row)
            row.recipe = created
        }
        try context.saveOrRollback()
        return created.toDomain()
    }

    public func update(_ recipe: Recipe, ingredients: [RecipeIngredient]?) throws(DomainError) -> Recipe {
        try validate(recipe, ingredients ?? [])
        let record = try model(recipe.id)
        record.apply(recipe)

        if let ingredients {
            let existing = Dictionary(uniqueKeysWithValues: record.ingredients.map { ($0.id, $0) })
            let keptIDs = Set(ingredients.map(\.id))
            for ingredient in ingredients {
                if let row = existing[ingredient.id] {
                    row.apply(ingredient)
                } else {
                    let row = RecipeIngredientModel(ingredient)
                    context.insert(row)
                    row.recipe = record
                }
            }
            for (id, row) in existing where !keptIDs.contains(id) {
                context.delete(row)
            }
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
        context.delete(try model(id))  // cascades to the recipe's ingredient rows
        try context.saveOrRollback()
    }

    public func usages(ofFood foodID: UUID) throws(DomainError) -> [RecipeIngredient] {
        let rows = try context.fetchOrThrow(
            FetchDescriptor<RecipeIngredientModel>(predicate: #Predicate { $0.foodID == foodID })
        )
        return rows.compactMap { row in row.recipe.map { row.toDomain(recipeID: $0.id) } }
    }

    public func caloriesPerPortion(for recipes: [Recipe]) throws(DomainError) -> [UUID: Double] {
        guard !recipes.isEmpty else { return [:] }
        let recipeIDs = Set(recipes.map(\.id))

        // Fetch 1: the ingredient rows of the whole batch.
        let rows = try context.fetchOrThrow(FetchDescriptor<RecipeIngredientModel>())
            .filter { row in row.recipe.map { recipeIDs.contains($0.id) } ?? false }
        let foodIDs = Set(rows.map(\.foodID))

        // Fetch 2: every food those rows reference.
        let foods = try context.fetchOrThrow(
            FetchDescriptor<FoodModel>(predicate: #Predicate { foodIDs.contains($0.id) })
        )
        let foodsByID = Dictionary(uniqueKeysWithValues: foods.map { ($0.id, $0.toDomain(includingPortions: false)) })
        let rowsByRecipe = Dictionary(grouping: rows) { $0.recipe?.id ?? UUID() }

        var result: [UUID: Double] = [:]
        for recipe in recipes {
            // An ingredient whose food vanished is skipped: this backs a list display, not
            // the page that owns a single recipe's integrity.
            let pairs = (rowsByRecipe[recipe.id] ?? []).compactMap { row -> (RecipeIngredient, Food)? in
                guard let food = foodsByID[row.foodID] else { return nil }
                return (row.toDomain(recipeID: recipe.id), food)
            }
            let totals = calculateRecipeTotals(ingredients: pairs)
            result[recipe.id] = calculatePortionNutrition(recipeTotals: totals, servings: recipe.servings).calories
        }
        return result
    }

    private func model(_ id: UUID) throws(DomainError) -> RecipeModel {
        let rows = try context.fetchOrThrow(FetchDescriptor<RecipeModel>(predicate: #Predicate { $0.id == id }))
        guard let row = rows.first else { throw .notFound(entity: "Recipe") }
        return row
    }

    private func validate(_ recipe: Recipe, _ ingredients: [RecipeIngredient]) throws(DomainError) {
        if recipe.servings <= 0 {
            throw .outOfRange(field: "servings", min: .leastNonzeroMagnitude, max: .greatestFiniteMagnitude)
        }
        for ingredient in ingredients {
            if case .failure(let error) = assertNonNegative(ingredient.quantity, field: "quantity") { throw error }
        }
    }
}
