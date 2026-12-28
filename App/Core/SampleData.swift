#if DEBUG
import Domain
import Foundation

extension AppEnvironment {
    /// Debug-only seed (launch argument `-seed-sample-data`) to look at screens without onboarding.
    func seedSampleData() {
        guard (try? profiles.current()) == nil else { return }
        _ = try? profiles.create(UserProfile(
            name: "François", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 85, currentWeight: 82, targetWeight: 78, sex: .male, age: 40, height: 180, activityLevel: .light
        ))
        let skyr = Food(
            name: "Skyr nature", nutrition: .init(calories: 63, protein: 11, carbs: 4, fat: 0.2),
            referenceQuantity: 100, referenceUnit: "g", isFavorite: true
        )
        let banana = Food(
            name: "Banane", nutrition: .init(calories: 89, protein: 1.1, carbs: 23, fat: 0.3),
            referenceQuantity: 100, referenceUnit: "g"
        )
        let granola = Food(
            name: "Granola", nutrition: .init(calories: 450, protein: 9, carbs: 62, fat: 17),
            referenceQuantity: 100, referenceUnit: "g"
        )
        for food in [skyr, banana, granola] { _ = try? foods.create(food) }
        let recipe = Recipe(name: "Bowl skyr banane", servings: 1, isFavorite: true)
        _ = try? recipes.create(recipe, ingredients: [
            RecipeIngredient(recipeID: recipe.id, foodID: skyr.id, quantity: 150, unit: "g"),
            RecipeIngredient(recipeID: recipe.id, foodID: banana.id, quantity: 100, unit: "g"),
            RecipeIngredient(recipeID: recipe.id, foodID: granola.id, quantity: 30, unit: "g"),
        ])
        // Five weeks of weighings from the start weight to the current one, and a walk today.
        let weighings: [(daysAgo: Int, kilos: Double)] = [(33, 85), (27, 84.4), (20, 83.9), (13, 83.1), (6, 82.5), (1, 82)]
        for (daysAgo, kilos) in weighings {
            let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
            _ = try? weights.create(WeightEntry(date: day, weight: kilos))
        }
        _ = try? activities.create(ActivityEntry(date: Date(), name: "Marche", durationMinutes: 30, caloriesBurned: 141))
        // A month of past lunches so the weekly figures and the 5-week chart have something to show.
        for daysAgo in 2...30 {
            let grams = 250.0 + Double(daysAgo * 37 % 160)
            _ = try? diary.create(DiaryEntry(
                date: dayBefore(Date(), days: daysAgo), mealType: .lunch, source: .food(id: granola.id, portionID: nil),
                quantity: grams, unit: "g", nutrition: calculateProportionalNutrition(food: granola, quantity: grams),
                label: granola.name
            ))
        }
        // `-seed-no-today` leaves today empty to see the "Reprendre plus vite" card.
        let skipToday = ProcessInfo.processInfo.arguments.contains("-seed-no-today")
        let days: [(Date, [(MealType, Food, Double)])] = [
            (Date(), skipToday ? [] : [(.breakfast, skyr, 150), (.breakfast, banana, 100), (.lunch, granola, 60)]),
            (dayBefore(Date()), [(.breakfast, granola, 50), (.dinner, skyr, 200), (.dinner, banana, 120)]),
        ]
        for (day, lines) in days {
            for (meal, food, grams) in lines {
                _ = try? diary.create(DiaryEntry(
                    date: day, mealType: meal, source: .food(id: food.id, portionID: nil), quantity: grams, unit: "g",
                    nutrition: calculateProportionalNutrition(food: food, quantity: grams), label: food.name
                ))
            }
        }
    }
}
#endif
