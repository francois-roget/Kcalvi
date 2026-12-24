import Domain
import Foundation

/// Totals of one day derived from its diary entries (RM04 to RM07).
struct DaySummary: Equatable {
    struct Meal: Equatable, Identifiable {
        var type: MealType
        var entries: [DiaryEntry]
        var id: MealType { type }
        var calories: Double { calculateConsumedCalories(entries) }
    }

    let entries: [DiaryEntry]
    let goal: Double
    let burned: Double

    init(entries: [DiaryEntry], goal: Double, burned: Double = 0) {
        self.entries = entries
        self.goal = goal
        self.burned = burned
    }

    var consumed: NutritionValues { calculateConsumedNutrition(entries) }
    var net: Double { calculateNetCalories(consumed: consumed.calories, burned: burned) }
    var remaining: Double { calculateRemainingCalories(goal: goal, net: net) }
    var isOver: Bool { isOverGoal(net: net, goal: goal) }

    /// Always four meals in display order, empty ones included.
    var meals: [Meal] {
        MealType.allCases.map { type in Meal(type: type, entries: entries.filter { $0.mealType == type }) }
    }
}
