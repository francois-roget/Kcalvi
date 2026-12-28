import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct WeekDataTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }()

    private func line(on date: Date, calories: Double, protein: Double = 0) -> DiaryEntry {
        DiaryEntry(
            date: date, mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 100, unit: "g",
            nutrition: .init(calories: calories, protein: protein, carbs: 0, fat: 0), label: "x"
        )
    }

    private func environment(goal: Double = 1600) async throws -> (AppEnvironment, Task<Void, Never>) {
        let profile = UserProfile(
            name: "A", dailyCalorieGoal: goal, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 70, currentWeight: 70, targetWeight: 65, sex: .female, age: 30, height: 165, activityLevel: .light
        )
        let env = AppEnvironment.preview(profile: profile)
        let observing = Task { await env.observeProfile() }
        for _ in 0..<200 where env.profile == nil { await Task.yield() }
        return (env, observing)
    }

    @Test func `Day totals combine the diary and the activities of each day`() throws {
        let env = AppEnvironment.preview()
        let start = weekBoundaries(containing: Date(), calendar: calendar).start
        let tuesday = try #require(calendar.date(byAdding: .day, value: 1, to: start))
        _ = try env.diary.create(line(on: start, calories: 800, protein: 40))
        _ = try env.diary.create(line(on: tuesday, calories: 500))
        _ = try env.activities.create(ActivityEntry(date: tuesday, name: "Marche", durationMinutes: 30, caloriesBurned: 150))

        let totals = try env.dayTotals(from: start, days: 7, calendar: calendar)
        #expect(totals.count == 7)
        #expect(totals[0].consumed.calories == 800 && totals[0].consumed.protein == 40)
        #expect(totals[1].net == 350)
        #expect(!totals[2].isLogged)
    }

    @Test func `The weekly figures use net calories (RM10)`() async throws {
        let (env, observing) = try await environment()
        defer { observing.cancel() }
        let start = weekBoundaries(containing: Date(), calendar: calendar).start
        _ = try env.diary.create(line(on: start, calories: 1800))
        _ = try env.activities.create(ActivityEntry(date: start, name: "Course", durationMinutes: 30, caloriesBurned: 300))

        let stats = try #require(env.weeklyStats(containing: Date(), calendar: calendar))
        #expect(stats.totalNet == 1500)
        #expect(stats.remaining == 11_200 - 1500)
    }

    @Test func `Recent weeks come oldest first and end with the current one`() async throws {
        let (env, observing) = try await environment()
        defer { observing.cancel() }
        let currentStart = weekBoundaries(containing: Date(), calendar: calendar).start
        let twoWeeksAgo = try #require(calendar.date(byAdding: .day, value: -14, to: currentStart))
        _ = try env.diary.create(line(on: twoWeeksAgo, calories: 1400))
        _ = try env.diary.create(line(on: currentStart, calories: 1900))

        let weeks = env.recentWeeklyStats(count: 5, endingWith: Date(), calendar: calendar)
        #expect(weeks.count == 5)
        #expect(weeks.last?.days.first?.date == calendar.startOfDay(for: currentStart))
        #expect(weeks[2].averageNet == 1400)
        #expect(weeks[4].averageNet == 1900)
        #expect(weeks[0].averageNet == nil)
    }
}
