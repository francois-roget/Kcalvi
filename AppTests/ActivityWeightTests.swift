import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct ActivityFormModelTests {
    @Test func `Estimate follows kind and duration`() {
        let model = ActivityFormModel()
        #expect(model.kind == .walking && model.minutes == 30)
        #expect(model.calories == 141)
        model.setMinutes(60)
        #expect(model.calories == 282)
        model.select(.running)
        #expect(model.calories == 630)
    }

    @Test func `A typed calorie value wins until the estimate inputs change`() {
        let model = ActivityFormModel()
        model.setCalories(200)
        #expect(model.calories == 200)
        model.setMinutes(45)
        #expect(model.calories == 212)  // 45 x 4.7 = 211.5, rounded
    }

    @Test func `Zero or negative calories are refused (RM14)`() {
        let model = ActivityFormModel()
        model.setMinutes(nil)
        #expect(model.makeEntry(on: Date()) == nil)
        #expect(model.errors[.calories] != nil)
        model.setCalories(-5)
        #expect(model.makeEntry(on: Date()) == nil)
        #expect(model.errors[.calories] == .negativeValue(field: "caloriesBurned"))
    }

    @Test func `Duration is optional when calories are typed`() throws {
        let model = ActivityFormModel()
        model.setMinutes(nil)
        model.setCalories(180)
        let entry = try #require(model.makeEntry(on: Date()))
        #expect(entry.durationMinutes == 0 && entry.caloriesBurned == 180)
    }

    @Test func `Other uses the typed name, with a fallback`() {
        let model = ActivityFormModel()
        model.select(.other)
        #expect(model.name == String(localized: ActivityKind.other.title))
        model.customName = "  Yoga "
        #expect(model.name == "Yoga")
    }

    @Test func `Saving stores the activity and burned calories reduce the net (RM05 to RM07)`() throws {
        let env = AppEnvironment.preview()
        let model = ActivityFormModel()
        #expect(model.save(using: env.activities))
        let today = try env.activities.entries(on: Date())
        #expect(today.count == 1 && today[0].caloriesBurned == 141)

        let burned = calculateBurnedCalories(today)
        let net = calculateNetCalories(consumed: 1700, burned: burned)
        #expect(net == 1559)
        #expect(calculateRemainingCalories(goal: 1600, net: net) == 41)
    }
}

@MainActor
struct WeightFormModelTests {
    @Test func `Steps nudge the value without floating point drift`() {
        let model = WeightFormModel(initial: 81.4, previous: 81.8)
        model.adjust(by: 0.1)
        model.adjust(by: 0.1)
        model.adjust(by: 0.1)
        #expect(model.weight == 81.7)
        model.adjust(by: -0.5)
        #expect(model.weight == 81.2)
    }

    @Test func `Delta is measured against the previous weighing`() {
        let model = WeightFormModel(initial: 81.4, previous: 81.8)
        #expect(model.delta == -0.4)
        #expect(WeightFormModel(initial: 70, previous: nil).delta == nil)
    }

    @Test func `A weight outside 30 to 300 kg is refused and reported`() {
        let env = AppEnvironment.preview()
        let model = WeightFormModel(initial: 30, previous: nil)
        model.adjust(by: -0.5)
        #expect(!model.save(using: env.weights))
        #expect(model.error == .outOfRange(field: "Weight", min: 30, max: 300))
        #expect((try? env.weights.all())?.isEmpty == true)
    }

    @Test func `Syncing follows the latest weighing, then holds when none is left`() async throws {
        let profile = UserProfile(
            name: "A", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 85, currentWeight: 85, targetWeight: 78, sex: .male, age: 40, height: 180, activityLevel: .light
        )
        let env = AppEnvironment.preview(profile: profile)
        // The environment mirrors the profile through its observation stream.
        let observing = Task { await env.observeProfile() }
        defer { observing.cancel() }
        for _ in 0..<200 where env.profile == nil { await Task.yield() }
        #expect(env.profile?.currentWeight == 85)

        let older = try env.weights.create(WeightEntry(date: Date(timeIntervalSinceNow: -86_400 * 3), weight: 84))
        let latest = try env.weights.create(WeightEntry(date: Date(), weight: 83.4))
        try env.syncCurrentWeight()
        #expect(try env.profiles.current()?.currentWeight == 83.4)

        // Deleting the latest weighing falls back to the one before it.
        try env.weights.delete(latest.id)
        try env.syncCurrentWeight()
        #expect(try env.profiles.current()?.currentWeight == older.weight)
    }
}
