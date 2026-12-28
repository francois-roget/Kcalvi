import Foundation
import Testing
@testable import Domain

struct StreakTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    private let origin = Date(timeIntervalSince1970: 1_788_000_000)

    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: origin)) ?? origin }

    private func streak(_ offsets: [Int], today: Int) -> Streak {
        calculateStreak(loggedDays: Set(offsets.map(day)), today: day(today), calendar: calendar)
    }

    @Test func `Counts consecutive logged days up to today`() {
        #expect(streak([0, 1, 2], today: 2) == Streak(current: 3, best: 3))
    }

    @Test func `Today still empty keeps yesterday's streak alive`() {
        #expect(streak([0, 1, 2], today: 3).current == 3)
    }

    @Test func `A missed day ends the current streak but not the record`() {
        #expect(streak([0, 1, 2, 3, 4, 7, 8], today: 8) == Streak(current: 2, best: 5))
        #expect(streak([0, 1, 2], today: 5).current == 0)
    }

    @Test func `No logged day means no streak`() {
        #expect(streak([], today: 3) == Streak(current: 0, best: 0))
    }

    @Test func `Several entries on one day count once`() {
        let twice = [day(0), day(0).addingTimeInterval(3_600), day(1)]
        #expect(calculateStreak(loggedDays: Set(twice), today: day(1), calendar: calendar).current == 2)
    }
}

struct EncouragementTests {
    private func total(_ kcal: Double) -> DayTotal {
        DayTotal(date: Date(timeIntervalSince1970: 0), consumed: NutritionValues(calories: kcal, protein: 0, carbs: 0, fat: 0))
    }

    private func week(remainingAfter totalNet: Double) -> WeeklyStats {
        WeeklyStats(days: [DayTotal(date: Date(timeIntervalSince1970: 0), consumed: NutritionValues(calories: totalNet, protein: 0, carbs: 0, fat: 0))], dailyGoal: 1600)
    }

    @Test func `A day in the target gets a congratulation`() {
        #expect(encouragement(day: total(1500), dailyGoal: 1600, week: week(remainingAfter: 1500)) == .dayInTarget)
    }

    @Test func `A higher day is reassured by what is left of the week`() {
        let stats = week(remainingAfter: 1725)
        #expect(encouragement(day: total(1725), dailyGoal: 1600, week: stats) == .dayAboveButWeekHolds(remainingWeekly: stats.remaining))
    }

    @Test func `Nothing to say on an empty day or a very low one`() {
        #expect(encouragement(day: total(0), dailyGoal: 1600, week: week(remainingAfter: 0)) == nil)
        #expect(encouragement(day: total(900), dailyGoal: 1600, week: week(remainingAfter: 900)) == nil)
    }
}
