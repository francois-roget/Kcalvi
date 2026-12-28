import Foundation
import Testing
@testable import Domain

@Suite struct WeeklyTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    /// Monday 7 September 2026.
    private var monday: Date { calendar.date(from: DateComponents(year: 2026, month: 9, day: 7, hour: 12)) ?? .now }

    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: monday) ?? .now }

    private func total(_ offset: Int, kcal: Double, protein: Double = 0, burned: Double = 0) -> DayTotal {
        DayTotal(
            date: calendar.startOfDay(for: day(offset)),
            consumed: NutritionValues(calories: kcal, protein: protein, carbs: 0, fat: 0), burned: burned
        )
    }

    @Test func `Day totals group entries and activities by local day`() {
        let entries = [
            DiaryEntry(date: day(0), mealType: .lunch, source: .recipe(id: UUID()), quantity: 1, unit: "x",
                       nutrition: NutritionValues(calories: 500, protein: 30, carbs: 0, fat: 0), label: "a"),
            DiaryEntry(date: day(0), mealType: .dinner, source: .recipe(id: UUID()), quantity: 1, unit: "x",
                       nutrition: NutritionValues(calories: 300, protein: 10, carbs: 0, fat: 0), label: "b"),
            DiaryEntry(date: day(2), mealType: .lunch, source: .recipe(id: UUID()), quantity: 1, unit: "x",
                       nutrition: NutritionValues(calories: 700, protein: 0, carbs: 0, fat: 0), label: "c"),
        ]
        let activities = [ActivityEntry(date: day(0), name: "Marche", durationMinutes: 30, caloriesBurned: 141)]
        let totals = buildDayTotals(start: monday, days: 7, diary: entries, activities: activities, calendar: calendar)

        #expect(totals.count == 7)
        #expect(totals[0].consumed.calories == 800 && totals[0].consumed.protein == 40)
        #expect(totals[0].burned == 141 && totals[0].net == 659)
        #expect(totals[1].consumed == .zero && !totals[1].isLogged)
        #expect(totals[2].consumed.calories == 700)
    }

    @Test func `RM09 to RM11 and F19 reproduce the spec example`() {
        // 7 820 of 11 200 kcal: 3 380 available.
        let days = [total(0, kcal: 1600), total(1, kcal: 1600), total(2, kcal: 1500), total(3, kcal: 1620), total(4, kcal: 1500)]
        let stats = WeeklyStats(days: days, dailyGoal: 1600)
        #expect(stats.budget == 11_200)
        #expect(stats.totalNet == 7_820)
        #expect(stats.remaining == 3_380)
    }

    @Test func `F20 divides what is left over the days left`() {
        #expect(calculateAverageAvailablePerDay(remainingBudget: 3_380, remainingDays: 2) == 1_690)
        #expect(calculateAverageAvailablePerDay(remainingBudget: 500, remainingDays: 0) == nil)
    }

    @Test func `Remaining days count today and run to Sunday (RM12)`() {
        #expect(weekRemainingDays(today: day(0), calendar: calendar) == 7)  // Monday
        #expect(weekRemainingDays(today: day(5), calendar: calendar) == 2)  // Saturday
        #expect(weekRemainingDays(today: day(6), calendar: calendar) == 1)  // Sunday
    }

    @Test func `Activity lowers the weekly net (RM10)`() {
        let stats = WeeklyStats(days: [total(0, kcal: 1800, burned: 300), total(1, kcal: 1500)], dailyGoal: 1600)
        #expect(stats.totalNet == 3_000)
    }

    @Test func `Averages and gap ignore days with nothing logged`() {
        let days = [total(0, kcal: 1800, protein: 90), total(1, kcal: 0), total(2, kcal: 1400, protein: 110), total(3, kcal: 0)]
        let stats = WeeklyStats(days: days, dailyGoal: 1600)
        #expect(stats.loggedDays.count == 2)
        #expect(stats.averageNet == 1_600)
        #expect(stats.averageProtein == 100)
        // +200 and -200 cancel out.
        #expect(stats.cumulativeGap == 0)
    }

    @Test func `An empty week has no averages`() {
        let stats = WeeklyStats(days: [total(0, kcal: 0)], dailyGoal: 1600)
        #expect(stats.averageNet == nil && stats.averageProtein == nil && stats.cumulativeGap == 0)
    }

    @Test func `The day in progress stays out of averages and gap once a day is complete`() {
        let days = [total(0, kcal: 1700, protein: 80), total(1, kcal: 300, protein: 10)]
        let stats = WeeklyStats(days: days, dailyGoal: 1600, today: day(1), calendar: calendar)
        #expect(stats.averageNet == 1_700)
        #expect(stats.averageProtein == 80)
        #expect(stats.cumulativeGap == 100)
        // Its calories still count toward the week's budget (RM10).
        #expect(stats.totalNet == 2_000)
    }

    @Test func `The day in progress is used when it is the only data`() {
        let stats = WeeklyStats(days: [total(0, kcal: 400)], dailyGoal: 1600, today: day(0), calendar: calendar)
        #expect(stats.averageNet == 400)
        #expect(stats.cumulativeGap == 0)
    }
}
