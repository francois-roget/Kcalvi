import Domain
import Foundation

// Domain <-> model mapping, kept in one place so the repositories stay about behavior.

extension UserProfileModel {
    func apply(_ profile: UserProfile) {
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
        updatedAt = .now
    }

    func toDomain() -> UserProfile {
        UserProfile(
            id: id, name: name, dailyCalorieGoal: dailyCalorieGoal, proteinGoal: proteinGoal,
            carbGoal: carbGoal, fatGoal: fatGoal, startWeight: startWeight,
            currentWeight: currentWeight, targetWeight: targetWeight,
            sex: Sex(rawValue: sexRaw) ?? .male, age: age, height: height,
            activityLevel: ActivityLevel(rawValue: activityLevelRaw) ?? .sedentary
        )
    }
}

extension FoodModel {
    /// Copies every editable field from `food` (not `id`, not `portions`).
    func apply(_ food: Food) {
        name = food.name
        brand = food.brand
        calories = food.nutrition.calories
        protein = food.nutrition.protein
        carbs = food.nutrition.carbs
        fat = food.nutrition.fat
        fiber = food.fiber
        sugar = food.sugar
        referenceQuantity = food.referenceQuantity
        referenceUnit = food.referenceUnit
        category = food.category
        barcode = food.barcode
        source = food.source
        isFavorite = food.isFavorite
        isArchived = food.isArchived
        updatedAt = .now
    }

    /// Search lists pass `includingPortions: false` to avoid loading the relationship per row.
    func toDomain(includingPortions: Bool = true) -> Food {
        Food(
            id: id, name: name, brand: brand,
            nutrition: NutritionValues(calories: calories, protein: protein, carbs: carbs, fat: fat),
            fiber: fiber, sugar: sugar, referenceQuantity: referenceQuantity,
            referenceUnit: referenceUnit, category: category, barcode: barcode, source: source,
            isFavorite: isFavorite, isArchived: isArchived,
            portions: includingPortions
                ? portions.sorted { $0.position < $1.position }.map { $0.toDomain(foodID: id) }
                : []
        )
    }
}

extension FoodPortionModel {
    func apply(_ portion: FoodPortion) {
        label = portion.label
        quantity = portion.quantity
        unit = portion.unit
        position = portion.position
    }

    func toDomain(foodID: UUID) -> FoodPortion {
        FoodPortion(id: id, foodID: foodID, label: label, quantity: quantity, unit: unit, position: position)
    }
}

extension RecipeModel {
    func apply(_ recipe: Recipe) {
        name = recipe.name
        servings = recipe.servings
        notes = recipe.notes
        isFavorite = recipe.isFavorite
        isArchived = recipe.isArchived
        updatedAt = .now
    }

    func toDomain() -> Recipe {
        Recipe(id: id, name: name, servings: servings, notes: notes, isFavorite: isFavorite, isArchived: isArchived)
    }
}

extension RecipeIngredientModel {
    func apply(_ ingredient: RecipeIngredient) {
        foodID = ingredient.foodID
        quantity = ingredient.quantity
        unit = ingredient.unit
        portionID = ingredient.portionID
    }

    func toDomain(recipeID: UUID) -> RecipeIngredient {
        RecipeIngredient(id: id, recipeID: recipeID, foodID: foodID, quantity: quantity, unit: unit, portionID: portionID)
    }
}

extension DiaryEntryModel {
    func apply(source: DiaryEntrySource) {
        switch source {
        case .food(let id, let portionID):
            foodID = id
            recipeID = nil
            self.portionID = portionID
        case .recipe(let id):
            foodID = nil
            recipeID = id
            portionID = nil
        }
    }

    func toDomain() -> DiaryEntry {
        let source: DiaryEntrySource =
            if let foodID { .food(id: foodID, portionID: portionID) }
            else if let recipeID { .recipe(id: recipeID) }
            // Unreachable through the repository (the source enum forbids "neither"); a
            // hand-edited store degrades to a recipe-less, food-less line instead of crashing.
            else { .food(id: UUID(), portionID: nil) }
        return DiaryEntry(
            id: id, date: date, mealType: MealType(rawValue: mealTypeRaw) ?? .snack,
            source: source, quantity: quantity, unit: unit,
            nutrition: NutritionValues(calories: calories, protein: protein, carbs: carbs, fat: fat),
            label: label
        )
    }
}

extension ActivityEntryModel {
    func toDomain() -> ActivityEntry {
        ActivityEntry(
            id: id, date: date, name: name, durationMinutes: durationMinutes,
            caloriesBurned: caloriesBurned, notes: notes, source: source
        )
    }
}

extension WeightEntryModel {
    func toDomain() -> WeightEntry {
        WeightEntry(id: id, date: date, weight: weight, notes: notes, source: source)
    }
}

extension BadgeModel {
    /// Nil for a type this version does not know (a badge written by a newer one).
    func toDomain() -> Badge? {
        guard let type = BadgeType(rawValue: typeRaw) else { return nil }
        return Badge(id: id, type: type, earnedDate: earnedDate, periodStart: periodStart, periodEnd: periodEnd)
    }
}
