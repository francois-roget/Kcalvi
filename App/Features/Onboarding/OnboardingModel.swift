import Domain
import Foundation
import Persistence

/// Draft state of the 3-step onboarding. Pure logic, no SwiftUI.
@MainActor @Observable
final class OnboardingModel {
    enum Field: Hashable { case sex, age, height, weight, target }

    enum Step { case welcome, profile, goal }

    static let paces: [Double] = [0.25, 0.5, 0.75]

    var step: Step = .welcome
    var name = ""
    var sex: Sex?
    var age: Double?
    var height: Double?
    var weight: Double?
    var targetWeight: Double?
    var activity: ActivityLevel = .light
    var pace: Double = 0.5
    private(set) var errors: [Field: DomainError] = [:]
    private(set) var saveError: DomainError?

    // MARK: Goal computation (Domain)

    var maintenance: Double {
        guard let sex, let age, let height, let weight else { return 0 }
        let bmr = calculateBMR(sex: sex, weightKg: weight, heightCm: height, age: age)
        return calculateTDEE(bmr: bmr, activityLevel: activity).rounded()
    }

    var deficit: Double { calculateDailyDeficit(weeklyRateKg: pace).rounded() }

    var dailyGoal: Double { calculateDailyCalorieGoal(tdee: maintenance, deficit: deficit) }

    var weeklyBudget: Double { calculateWeeklyBudget(dailyGoal: dailyGoal) }

    var macros: NutritionValues {
        calculateSuggestedMacros(dailyCalorieGoal: dailyGoal, currentWeightKg: weight ?? 0)
    }

    // MARK: Validation

    /// Validates the profile step; returns true when the flow can continue.
    func validateProfile() -> Bool {
        var found: [Field: DomainError] = [:]
        if sex == nil { found[.sex] = .invalidNumber(field: "Sex") }
        record(.age, age.map(assertValidAge) ?? .failure(.invalidNumber(field: "Age")), into: &found)
        record(.height, height.map(assertValidHeight) ?? .failure(.invalidNumber(field: "Height")), into: &found)
        record(.weight, weight.map(assertValidWeight) ?? .failure(.invalidNumber(field: "Weight")), into: &found)
        record(.target, targetWeight.map(assertValidWeight) ?? .failure(.invalidNumber(field: "Target")), into: &found)
        errors = found
        return found.isEmpty
    }

    private func record(_ field: Field, _ result: Result<Double, DomainError>, into found: inout [Field: DomainError]) {
        if case .failure(let error) = result { found[field] = error }
    }

    // MARK: Output

    func makeProfile() -> UserProfile? {
        guard let sex, let age, let height, let weight, let targetWeight else { return nil }
        let macros = macros
        return UserProfile(
            name: name.trimmingCharacters(in: .whitespaces),
            dailyCalorieGoal: dailyGoal,
            proteinGoal: macros.protein, carbGoal: macros.carbs, fatGoal: macros.fat,
            startWeight: weight, currentWeight: weight, targetWeight: targetWeight,
            sex: sex, age: Int(age), height: height, activityLevel: activity
        )
    }

    /// Creates the profile; on success the observing root view leaves onboarding.
    func finish(using repository: any ProfileRepository) {
        guard let profile = makeProfile() else { return }
        do throws(DomainError) {
            _ = try repository.create(profile)
            saveError = nil
        } catch {
            saveError = error
        }
    }
}
