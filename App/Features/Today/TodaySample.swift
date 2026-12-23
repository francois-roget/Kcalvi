import SwiftUI

/// Sample data until the screen is wired to the repositories (phase 4).
struct TodaySnapshot {
    struct Macro {
        var kind: MacroKind
        var value: Double
        var goal: Double
    }

    struct Meal: Identifiable {
        var id: String
        var title: LocalizedStringKey
        var detail: String?
        var kcal: Int?
    }

    var firstName: String
    var date: Date
    var streakDays: Int
    var consumed: Int
    var goal: Int
    var burned: Int
    var macros: [Macro]
    var meals: [Meal]
    /// Calories per day of the week (Monday first); nil = not yet logged.
    var weekDays: [Int?]
    var weekBudget: Int

    var remaining: Int { goal - consumed }
    var weekConsumed: Int { weekDays.compactMap { $0 }.reduce(0, +) }

    static var sample: TodaySnapshot { TodaySnapshot(
        firstName: "François",
        date: Date(timeIntervalSince1970: 1_755_259_200), // Fri 15 Aug 2025 12:00 UTC
        streakDays: 5,
        consumed: 1245, goal: 1600, burned: 210,
        macros: [
            .init(kind: .protein, value: 82, goal: 100),
            .init(kind: .carbs, value: 125, goal: 160),
            .init(kind: .fat, value: 48, goal: 60),
        ],
        meals: [
            .init(id: "breakfast", title: "meal.breakfast", detail: "Skyr, banane, granola", kcal: 320),
            .init(id: "lunch", title: "meal.lunch", detail: "Salade poulet feta", kcal: 485),
            .init(id: "snack", title: "meal.snack", detail: "Amandes", kcal: 120),
            .init(id: "dinner", title: "meal.dinner", detail: nil, kcal: nil),
        ],
        weekDays: [1580, 1710, 1490, 1245, nil, nil, nil],
        weekBudget: 11_200
    ) }
}
