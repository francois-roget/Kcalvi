import Foundation

// MARK: - Nutrition (RM02, RM03, F09)

/// RM02: scales a food's nutrition linearly to `quantity` (in the food's reference unit).
public func calculateProportionalNutrition(food: Food, quantity: Double) -> NutritionValues {
    multiplyNutrition(food.nutrition, factor: quantity / food.referenceQuantity)
}

/// Converts a portion count (e.g. 2 pots) into a quantity in the food's reference unit.
/// `FoodPortion.quantity` is already expressed in that unit, so this is a plain multiply.
/// The conversion must happen BEFORE a quantity is stored, never at calculation time,
/// otherwise `calculateProportionalNutrition` would mix two different units.
public func convertPortionToReferenceQuantity(portion: FoodPortion, count: Double) -> Double {
    count * portion.quantity
}

/// RM03: recipe totals from its ingredients.
public func calculateRecipeTotals(ingredients: [(ingredient: RecipeIngredient, food: Food)]) -> NutritionValues {
    ingredients.reduce(.zero) { totals, pair in
        add(totals, calculateProportionalNutrition(food: pair.food, quantity: pair.ingredient.quantity))
    }
}

/// F09: nutrition of one portion of a recipe.
public func calculatePortionNutrition(recipeTotals: NutritionValues, servings: Double) -> NutritionValues {
    NutritionValues(
        calories: recipeTotals.calories / servings,
        protein: recipeTotals.protein / servings,
        carbs: recipeTotals.carbs / servings,
        fat: recipeTotals.fat / servings
    )
}

/// Exact inverse of `calculatePortionNutrition`: per-portion values x portions consumed.
/// Deliberately not a division by `1 / factor`, which would give infinity at factor 0.
public func multiplyNutrition(_ values: NutritionValues, factor: Double) -> NutritionValues {
    NutritionValues(
        calories: values.calories * factor,
        protein: values.protein * factor,
        carbs: values.carbs * factor,
        fat: values.fat * factor
    )
}

private func add(_ a: NutritionValues, _ b: NutritionValues) -> NutritionValues {
    NutritionValues(
        calories: a.calories + b.calories,
        protein: a.protein + b.protein,
        carbs: a.carbs + b.carbs,
        fat: a.fat + b.fat
    )
}

// MARK: - Daily balance (RM04 to RM07)

/// Sums a day's diary entries (values are already frozen on each entry, RM16).
public func calculateConsumedNutrition(_ entries: [DiaryEntry]) -> NutritionValues {
    entries.reduce(.zero) { add($0, $1.nutrition) }
}

/// RM04
public func calculateConsumedCalories(_ entries: [DiaryEntry]) -> Double {
    calculateConsumedNutrition(entries).calories
}

/// RM05
public func calculateBurnedCalories(_ entries: [ActivityEntry]) -> Double {
    entries.reduce(0) { $0 + $1.caloriesBurned }
}

/// RM06
public func calculateNetCalories(consumed: Double, burned: Double) -> Double {
    consumed - burned
}

/// RM07
public func calculateRemainingCalories(goal: Double, net: Double) -> Double {
    goal - net
}

/// Threshold at which gauge, day total and status pill switch to the "over goal" state.
public func isOverGoal(net: Double, goal: Double) -> Bool {
    net > goal
}

// MARK: - Weekly budget (RM09 to RM12)

/// RM09
public func calculateWeeklyBudget(dailyGoal: Double) -> Double {
    dailyGoal * 7
}

/// RM10
public func calculateWeeklyNetConsumption(dailyNets: [Double]) -> Double {
    dailyNets.reduce(0, +)
}

/// RM11
public func calculateRemainingWeeklyBudget(budget: Double, consumed: Double) -> Double {
    budget - consumed
}

/// RM12: the week runs Monday to Sunday. `end` is the last instant of Sunday.
public func weekBoundaries(containing date: Date, calendar: Calendar = .current) -> (start: Date, end: Date) {
    var calendar = calendar
    calendar.firstWeekday = 2
    // A calendar that cannot resolve a week (never the case for Gregorian) degrades to the day itself.
    guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return (date, date) }
    return (interval.start, interval.end.addingTimeInterval(-0.001))
}

// MARK: - Onboarding (Mifflin-St Jeor x activity factor - deficit)

public func activityMultiplier(for level: ActivityLevel) -> Double {
    switch level {
    case .sedentary: 1.2
    case .light: 1.375
    case .active: 1.55
    case .veryActive: 1.725
    }
}

private let kcalPerKgBodyMass = 7700.0
private let proteinGramsPerKg = 1.6
private let fatCalorieShare = 0.25

/// Mifflin-St Jeor.
public func calculateBMR(sex: Sex, weightKg: Double, heightCm: Double, age: Double) -> Double {
    let base = 10 * weightKg + 6.25 * heightCm - 5 * age
    return sex == .male ? base + 5 : base - 161
}

public func calculateTDEE(bmr: Double, activityLevel: ActivityLevel) -> Double {
    bmr * activityMultiplier(for: activityLevel)
}

public func calculateDailyDeficit(weeklyRateKg: Double) -> Double {
    weeklyRateKg * kcalPerKgBodyMass / 7
}

public func calculateDailyCalorieGoal(tdee: Double, deficit: Double) -> Double {
    max(dailyGoalRange.lowerBound, (tdee - deficit).rounded())
}

private func roundToNearest5(_ value: Double) -> Double {
    (value / 5).rounded() * 5
}

public func calculateSuggestedMacros(dailyCalorieGoal: Double, currentWeightKg: Double) -> NutritionValues {
    let protein = roundToNearest5(proteinGramsPerKg * currentWeightKg)
    let fat = roundToNearest5(fatCalorieShare * dailyCalorieGoal / 9)
    let carbs = roundToNearest5(max(0, dailyCalorieGoal - protein * 4 - fat * 9) / 4)
    return NutritionValues(calories: dailyCalorieGoal, protein: protein, carbs: carbs, fat: fat)
}

extension UserProfile {
    /// Whether the stored macros are exactly the suggested ones for the current goal and weight
    /// (the "automatic" mode of the goals screen), as opposed to macros set by hand.
    public var hasSuggestedMacros: Bool {
        let suggested = calculateSuggestedMacros(dailyCalorieGoal: dailyCalorieGoal, currentWeightKg: currentWeight)
        return suggested.protein == proteinGoal && suggested.carbs == carbGoal && suggested.fat == fatGoal
    }
}
