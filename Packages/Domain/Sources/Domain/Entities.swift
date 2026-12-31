import Foundation

public enum Sex: String, Sendable, Codable, CaseIterable {
    case male, female
}

public enum ActivityLevel: String, Sendable, Codable, CaseIterable {
    case sedentary, light, active, veryActive
}

/// Calories (kcal) and macros (g). Also used for per-portion and per-recipe totals.
public struct NutritionValues: Sendable, Equatable, Codable {
    public var calories: Double
    public var protein: Double
    public var carbs: Double
    public var fat: Double

    public init(calories: Double, protein: Double, carbs: Double, fat: Double) {
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }

    public static let zero = NutritionValues(calories: 0, protein: 0, carbs: 0, fat: 0)
}

/// A named quick portion of a food (e.g. "1 pot" = 150 g). `quantity` is always expressed
/// in the owning food's `referenceUnit`.
public struct FoodPortion: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var foodID: UUID
    public var label: String
    public var quantity: Double
    public var unit: String
    public var position: Int

    public init(id: UUID = UUID(), foodID: UUID, label: String, quantity: Double, unit: String, position: Int) {
        self.id = id
        self.foodID = foodID
        self.label = label
        self.quantity = quantity
        self.unit = unit
        self.position = position
    }
}

public struct Food: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var brand: String?
    /// Nutrition values per `referenceQuantity` of `referenceUnit`.
    public var nutrition: NutritionValues
    public var fiber: Double?
    public var sugar: Double?
    public var referenceQuantity: Double
    public var referenceUnit: String
    public var category: String?
    public var barcode: String?
    public var source: String?
    public var isFavorite: Bool
    public var isArchived: Bool
    public var portions: [FoodPortion]

    public init(
        id: UUID = UUID(),
        name: String,
        brand: String? = nil,
        nutrition: NutritionValues,
        fiber: Double? = nil,
        sugar: Double? = nil,
        referenceQuantity: Double,
        referenceUnit: String,
        category: String? = nil,
        barcode: String? = nil,
        source: String? = nil,
        isFavorite: Bool = false,
        isArchived: Bool = false,
        portions: [FoodPortion] = []
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.nutrition = nutrition
        self.fiber = fiber
        self.sugar = sugar
        self.referenceQuantity = referenceQuantity
        self.referenceUnit = referenceUnit
        self.category = category
        self.barcode = barcode
        self.source = source
        self.isFavorite = isFavorite
        self.isArchived = isArchived
        self.portions = portions
    }
}

public struct Recipe: Sendable, Equatable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var servings: Double
    public var notes: String?
    public var isFavorite: Bool
    public var isArchived: Bool

    public init(id: UUID = UUID(), name: String, servings: Double, notes: String? = nil, isFavorite: Bool = false, isArchived: Bool = false) {
        self.id = id
        self.name = name
        self.servings = servings
        self.notes = notes
        self.isFavorite = isFavorite
        self.isArchived = isArchived
    }
}

public struct RecipeIngredient: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var recipeID: UUID
    public var foodID: UUID
    /// Already expressed in the food's reference unit (see `convertPortionToReferenceQuantity`).
    public var quantity: Double
    public var unit: String
    /// The portion this ingredient was entered through, if any. May dangle if that portion
    /// was later deleted: resolve defensively.
    public var portionID: UUID?

    public init(id: UUID = UUID(), recipeID: UUID, foodID: UUID, quantity: Double, unit: String, portionID: UUID? = nil) {
        self.id = id
        self.recipeID = recipeID
        self.foodID = foodID
        self.quantity = quantity
        self.unit = unit
        self.portionID = portionID
    }
}

/// Where a diary line comes from. A discriminated union so that "both a food and a recipe"
/// (or neither) cannot be represented. A portion only makes sense for a food source.
public enum DiaryEntrySource: Sendable, Hashable {
    case food(id: UUID, portionID: UUID?)
    case recipe(id: UUID)
}

/// A diary line. Nutrition values and `label` are frozen at write time (RM16): later edits
/// or deletion of the linked food/recipe never change history.
public struct DiaryEntry: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var mealType: MealType
    public var source: DiaryEntrySource
    public var quantity: Double
    public var unit: String
    public var nutrition: NutritionValues
    public var label: String

    public init(
        id: UUID = UUID(),
        date: Date,
        mealType: MealType,
        source: DiaryEntrySource,
        quantity: Double,
        unit: String,
        nutrition: NutritionValues,
        label: String
    ) {
        self.id = id
        self.date = date
        self.mealType = mealType
        self.source = source
        self.quantity = quantity
        self.unit = unit
        self.nutrition = nutrition
        self.label = label
    }

    /// F14: the same entry with another quantity and/or meal. The frozen nutrition scales in
    /// proportion to the quantity already recorded; the live food or recipe is never re-read
    /// (RM16), since its sheet may have changed since. Nil when either quantity is not positive.
    public func resized(quantity newQuantity: Double, meal newMeal: MealType? = nil) -> DiaryEntry? {
        guard newQuantity > 0, quantity > 0 else { return nil }
        var edited = self
        edited.quantity = newQuantity
        edited.nutrition = multiplyNutrition(nutrition, factor: newQuantity / quantity)
        edited.mealType = newMeal ?? mealType
        return edited
    }

    /// F15: a copy for another day and/or meal. It gets a new identity and keeps the frozen
    /// quantity, nutrition and label (RM16): a copy never re-reads the live food or recipe.
    public func duplicated(on date: Date, meal: MealType? = nil) -> DiaryEntry {
        DiaryEntry(
            date: date, mealType: meal ?? mealType, source: source, quantity: quantity,
            unit: unit, nutrition: nutrition, label: label
        )
    }
}

public struct ActivityEntry: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var name: String
    public var durationMinutes: Double
    public var caloriesBurned: Double
    public var notes: String?
    /// Where the entry came from: nil for a hand-made entry, `HealthSource.make(...)` for Apple Health.
    public var source: String?

    public init(id: UUID = UUID(), date: Date, name: String, durationMinutes: Double, caloriesBurned: Double, notes: String? = nil, source: String? = nil) {
        self.id = id
        self.date = date
        self.name = name
        self.durationMinutes = durationMinutes
        self.caloriesBurned = caloriesBurned
        self.notes = notes
        self.source = source
    }
}

public struct WeightEntry: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var weight: Double
    public var notes: String?
    /// Where the entry came from: nil for a hand-made entry, `HealthSource.make(...)` for Apple Health.
    public var source: String?

    public init(id: UUID = UUID(), date: Date, weight: Double, notes: String? = nil, source: String? = nil) {
        self.id = id
        self.date = date
        self.weight = weight
        self.notes = notes
        self.source = source
    }
}

public struct Badge: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var type: BadgeType
    public var earnedDate: Date
    public var periodStart: Date
    public var periodEnd: Date

    public init(id: UUID = UUID(), type: BadgeType, earnedDate: Date, periodStart: Date, periodEnd: Date) {
        self.id = id
        self.type = type
        self.earnedDate = earnedDate
        self.periodStart = periodStart
        self.periodEnd = periodEnd
    }
}

/// The single user profile created by onboarding.
public struct UserProfile: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var dailyCalorieGoal: Double
    public var proteinGoal: Double
    public var carbGoal: Double
    public var fatGoal: Double
    public var startWeight: Double
    public var currentWeight: Double
    public var targetWeight: Double
    public var sex: Sex
    public var age: Int
    public var height: Double
    public var activityLevel: ActivityLevel

    public init(
        id: UUID = UUID(),
        name: String,
        dailyCalorieGoal: Double,
        proteinGoal: Double,
        carbGoal: Double,
        fatGoal: Double,
        startWeight: Double,
        currentWeight: Double,
        targetWeight: Double,
        sex: Sex,
        age: Int,
        height: Double,
        activityLevel: ActivityLevel
    ) {
        self.id = id
        self.name = name
        self.dailyCalorieGoal = dailyCalorieGoal
        self.proteinGoal = proteinGoal
        self.carbGoal = carbGoal
        self.fatGoal = fatGoal
        self.startWeight = startWeight
        self.currentWeight = currentWeight
        self.targetWeight = targetWeight
        self.sex = sex
        self.age = age
        self.height = height
        self.activityLevel = activityLevel
    }
}
