import Domain
import Testing
@testable import Kcalvi

@MainActor
struct OnboardingModelTests {
    private func filledModel() -> OnboardingModel {
        let model = OnboardingModel()
        model.name = " François "
        model.sex = .male
        model.age = 40
        model.height = 180
        model.weight = 85
        model.targetWeight = 78
        model.activity = .light
        model.pace = 0.5
        return model
    }

    @Test func `Empty profile step is refused on every field`() {
        let model = OnboardingModel()
        #expect(!model.validateProfile())
        #expect(Set(model.errors.keys) == [.sex, .age, .height, .weight, .target])
    }

    @Test func `Out of range age is refused with its range`() {
        let model = filledModel()
        model.age = 12
        #expect(!model.validateProfile())
        #expect(model.errors[.age] == .outOfRange(field: "Age", min: 15, max: 100))
    }

    @Test func `Valid profile step passes`() {
        #expect(filledModel().validateProfile())
    }

    @Test func `Goal follows Mifflin-St Jeor, activity factor and pace`() {
        let model = filledModel()
        // BMR = 850 + 1125 - 200 + 5 = 1780; TDEE = 1780 x 1.375 = 2447.5 -> 2448
        #expect(model.maintenance == 2448)
        // 0.5 kg/week x 7700 / 7 = 550
        #expect(model.deficit == 550)
        #expect(model.dailyGoal == 1898)
        #expect(model.weeklyBudget == 1898 * 7)
    }

    @Test func `Profile is created from the draft`() throws {
        let env = try AppEnvironment(inMemory: true)
        let model = filledModel()
        #expect(model.validateProfile())
        model.finish(using: env.profiles)
        let stored = try #require(try env.profiles.current())
        #expect(stored.name == "François")
        #expect(stored.dailyCalorieGoal == 1898)
        #expect(stored.startWeight == 85)
        #expect(model.saveError == nil)
    }

    @Test func `Second creation reports profileAlreadyExists`() throws {
        let env = try AppEnvironment(inMemory: true)
        let model = filledModel()
        model.finish(using: env.profiles)
        model.finish(using: env.profiles)
        #expect(model.saveError == .profileAlreadyExists)
    }
}
