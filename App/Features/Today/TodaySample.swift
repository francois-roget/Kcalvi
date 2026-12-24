import Domain
import SwiftUI

/// Everything the Today screen shows, derived from the profile and the diary.
struct TodaySnapshot {
    struct Macro {
        var kind: MacroKind
        var value: Double
        var goal: Double
    }

    struct Meal: Identifiable {
        var type: MealType
        var detail: String?
        var kcal: Int?
        var id: MealType { type }
    }

    var firstName: String
    var date: Date
    var streakDays: Int
    var consumed: Int
    var goal: Int
    var burned: Int
    var macros: [Macro]
    var meals: [Meal]
    /// Calories per day of the week (Monday first); nil = nothing logged / not yet.
    var weekDays: [Int?]
    var weekBudget: Int
    /// Today's activities (RM05), shown under the meals.
    var activities: [ActivityEntry] = []

    var remaining: Int { goal - consumed + burned }
    var weekConsumed: Int { weekDays.compactMap { $0 }.reduce(0, +) }

    init(
        firstName: String, date: Date, streakDays: Int, consumed: Int, goal: Int, burned: Int,
        macros: [Macro], meals: [Meal], weekDays: [Int?], weekBudget: Int
    ) {
        self.firstName = firstName
        self.date = date
        self.streakDays = streakDays
        self.consumed = consumed
        self.goal = goal
        self.burned = burned
        self.macros = macros
        self.meals = meals
        self.weekDays = weekDays
        self.weekBudget = weekBudget
    }

    /// Builds the snapshot from stored data. `weekEntries` holds the diary entries of each day of
    /// the current week, Monday first (empty for days without entries or in the future).
    init(
        profile: UserProfile, date: Date, entries: [DiaryEntry], weekEntries: [[DiaryEntry]],
        activities: [ActivityEntry] = [], today: Date = Date(), calendar: Calendar = .current
    ) {
        let summary = DaySummary(entries: entries, goal: profile.dailyCalorieGoal, burned: calculateBurnedCalories(activities))
        let nutrition = summary.consumed
        let week = weekBoundaries(containing: date, calendar: calendar).start
        let days: [Int?] = weekEntries.enumerated().map { offset, dayEntries in
            guard let day = calendar.date(byAdding: .day, value: offset, to: week) else { return nil }
            if day > today && dayEntries.isEmpty { return nil }
            return dayEntries.isEmpty ? nil : Int(calculateConsumedCalories(dayEntries).rounded())
        }
        self.init(
            firstName: profile.name, date: date, streakDays: 0,
            consumed: Int(nutrition.calories.rounded()), goal: Int(profile.dailyCalorieGoal), burned: Int(summary.burned.rounded()),
            macros: [
                Macro(kind: .protein, value: nutrition.protein, goal: profile.proteinGoal),
                Macro(kind: .carbs, value: nutrition.carbs, goal: profile.carbGoal),
                Macro(kind: .fat, value: nutrition.fat, goal: profile.fatGoal),
            ],
            meals: summary.meals.map { meal in
                Meal(
                    type: meal.type,
                    detail: meal.entries.isEmpty ? nil : meal.entries.map(\.label).joined(separator: ", "),
                    kcal: meal.entries.isEmpty ? nil : Int(meal.calories.rounded())
                )
            },
            weekDays: days, weekBudget: Int(calculateWeeklyBudget(dailyGoal: profile.dailyCalorieGoal))
        )
        self.activities = activities
    }

    static var sample: TodaySnapshot {
        TodaySnapshot(
            firstName: "François",
            date: Date(timeIntervalSince1970: 1_755_259_200),
            streakDays: 5, consumed: 1245, goal: 1600, burned: 210,
            macros: [
                .init(kind: .protein, value: 82, goal: 100),
                .init(kind: .carbs, value: 125, goal: 160),
                .init(kind: .fat, value: 48, goal: 60),
            ],
            meals: [
                .init(type: .breakfast, detail: "Skyr, banane, granola", kcal: 320),
                .init(type: .lunch, detail: "Salade poulet feta", kcal: 485),
                .init(type: .snack, detail: "Amandes", kcal: 120),
                .init(type: .dinner, detail: nil, kcal: nil),
            ],
            weekDays: [1580, 1710, 1490, 1245, nil, nil, nil],
            weekBudget: 11_200
        )
    }
}
