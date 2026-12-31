import Domain
import Foundation
import SwiftData

// SwiftData models mirror the domain entities one to one. They hold storage concerns only
// (no business logic) and never leave this module: repositories map them to/from Domain
// value types.
//
// RM16 (immutable history): DiaryEntryModel keeps plain `UUID` references to foods and
// recipes instead of relationships, so deleting or editing a food/recipe can never cascade
// into or alter an existing diary line.

@Model
final class UserProfileModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var dailyCalorieGoal: Double
    var proteinGoal: Double
    var carbGoal: Double
    var fatGoal: Double
    var startWeight: Double
    var currentWeight: Double
    var targetWeight: Double
    var sexRaw: String
    var age: Int
    var height: Double
    var activityLevelRaw: String
    var createdAt: Date
    var updatedAt: Date

    init(_ profile: UserProfile, now: Date = .now) {
        id = profile.id
        name = profile.name
        dailyCalorieGoal = profile.dailyCalorieGoal
        proteinGoal = profile.proteinGoal
        carbGoal = profile.carbGoal
        fatGoal = profile.fatGoal
        startWeight = profile.startWeight
        currentWeight = profile.currentWeight
        targetWeight = profile.targetWeight
        sexRaw = profile.sex.rawValue
        age = profile.age
        height = profile.height
        activityLevelRaw = profile.activityLevel.rawValue
        createdAt = now
        updatedAt = now
    }
}

@Model
final class FoodModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var brand: String?
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double?
    var sugar: Double?
    var referenceQuantity: Double
    var referenceUnit: String
    var category: String?
    var barcode: String?
    var source: String?
    var isFavorite: Bool
    var isArchived: Bool
    /// Owned by the food: deleting the food deletes its portions.
    @Relationship(deleteRule: .cascade, inverse: \FoodPortionModel.food)
    var portions: [FoodPortionModel] = []
    var createdAt: Date
    var updatedAt: Date

    init(_ food: Food, now: Date = .now) {
        id = food.id
        name = food.name
        calories = food.nutrition.calories
        protein = food.nutrition.protein
        carbs = food.nutrition.carbs
        fat = food.nutrition.fat
        referenceQuantity = food.referenceQuantity
        referenceUnit = food.referenceUnit
        isFavorite = food.isFavorite
        isArchived = food.isArchived
        createdAt = now
        updatedAt = now
        apply(food)
    }
}

@Model
final class FoodPortionModel {
    @Attribute(.unique) var id: UUID
    var food: FoodModel?
    var label: String
    /// Expressed in the owning food's reference unit.
    var quantity: Double
    var unit: String
    var position: Int

    init(_ portion: FoodPortion) {
        id = portion.id
        label = portion.label
        quantity = portion.quantity
        unit = portion.unit
        position = portion.position
    }
}

@Model
final class RecipeModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var servings: Double
    var notes: String?
    var isFavorite: Bool
    var isArchived: Bool
    /// Owned by the recipe: deleting the recipe deletes its ingredient rows.
    @Relationship(deleteRule: .cascade, inverse: \RecipeIngredientModel.recipe)
    var ingredients: [RecipeIngredientModel] = []
    var createdAt: Date
    var updatedAt: Date

    init(_ recipe: Recipe, now: Date = .now) {
        id = recipe.id
        name = recipe.name
        servings = recipe.servings
        notes = recipe.notes
        isFavorite = recipe.isFavorite
        isArchived = recipe.isArchived
        createdAt = now
        updatedAt = now
    }
}

@Model
final class RecipeIngredientModel {
    @Attribute(.unique) var id: UUID
    var recipe: RecipeModel?
    /// A plain reference (not a relationship): foods are shared, and RM15 forbids deleting
    /// a food that a recipe still uses.
    var foodID: UUID
    var quantity: Double
    var unit: String
    var portionID: UUID?

    init(_ ingredient: RecipeIngredient) {
        id = ingredient.id
        foodID = ingredient.foodID
        quantity = ingredient.quantity
        unit = ingredient.unit
        portionID = ingredient.portionID
    }
}

@Model
final class DiaryEntryModel {
    @Attribute(.unique) var id: UUID
    /// Start of the local day (see `DiaryRepository`).
    var date: Date
    var mealTypeRaw: String
    var foodID: UUID?
    var recipeID: UUID?
    var portionID: UUID?
    var quantity: Double
    var unit: String
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var label: String
    var createdAt: Date
    var updatedAt: Date

    init(_ entry: DiaryEntry, date: Date, now: Date = .now) {
        id = entry.id
        self.date = date
        mealTypeRaw = entry.mealType.rawValue
        quantity = entry.quantity
        unit = entry.unit
        calories = entry.nutrition.calories
        protein = entry.nutrition.protein
        carbs = entry.nutrition.carbs
        fat = entry.nutrition.fat
        label = entry.label
        createdAt = now
        updatedAt = now
        apply(source: entry.source)
    }
}

@Model
final class ActivityEntryModel {
    @Attribute(.unique) var id: UUID
    var date: Date
    var name: String
    var durationMinutes: Double
    var caloriesBurned: Double
    var notes: String?
    /// Nil for a hand-made entry, `HealthSource.make(...)` for one imported from Apple Health.
    var source: String?

    init(_ entry: ActivityEntry) {
        id = entry.id
        date = entry.date
        name = entry.name
        durationMinutes = entry.durationMinutes
        caloriesBurned = entry.caloriesBurned
        notes = entry.notes
        source = entry.source
    }
}

@Model
final class WeightEntryModel {
    @Attribute(.unique) var id: UUID
    var date: Date
    var weight: Double
    var notes: String?
    /// Nil for a hand-made entry, `HealthSource.make(...)` for one imported from Apple Health.
    var source: String?

    init(_ entry: WeightEntry) {
        id = entry.id
        date = entry.date
        weight = entry.weight
        notes = entry.notes
        source = entry.source
    }
}

@Model
final class BadgeModel {
    @Attribute(.unique) var id: UUID
    var typeRaw: String
    var earnedDate: Date
    var periodStart: Date
    var periodEnd: Date

    init(_ badge: Badge) {
        id = badge.id
        typeRaw = badge.type.rawValue
        earnedDate = badge.earnedDate
        periodStart = badge.periodStart
        periodEnd = badge.periodEnd
    }
}

/// A search that found nothing, counted per query (see `EmptySearch`). Local only.
@Model
final class EmptySearchModel {
    @Attribute(.unique) var query: String
    var count: Int
    var firstSeen: Date
    var lastSeen: Date

    init(query: String, at date: Date) {
        self.query = query
        count = 1
        firstSeen = date
        lastSeen = date
    }

    func toDomain() -> EmptySearch {
        EmptySearch(query: query, count: count, firstSeen: firstSeen, lastSeen: lastSeen)
    }
}

/// Where the Apple Health sync stopped: one opaque anchor per sample type, so the next sync only
/// reads what is new. A single row, created on the first import. Local only.
@Model
final class HealthSyncStateModel {
    var weightAnchor: Data?
    var workoutAnchor: Data?
    var lastSync: Date?

    init() {}
}
