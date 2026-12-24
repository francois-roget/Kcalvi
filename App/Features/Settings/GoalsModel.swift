import Domain
import Foundation
import Persistence

/// Draft state of the goals screen (2r): calorie goal, macros and target weight, edited after
/// onboarding. Pure logic, no SwiftUI.
@MainActor @Observable
final class GoalsModel {
    enum MacroMode { case automatic, manual }

    static let macroStep = 5.0
    static let weightStep = 0.5

    private let original: UserProfile
    private(set) var dailyGoal: Double
    private(set) var protein: Double
    private(set) var carbs: Double
    private(set) var fat: Double
    private(set) var targetWeight: Double
    private(set) var error: DomainError?

    var mode: MacroMode {
        didSet { if mode == .automatic { applySuggestedMacros() } }
    }

    init(profile: UserProfile) {
        original = profile
        dailyGoal = profile.dailyCalorieGoal
        protein = profile.proteinGoal
        carbs = profile.carbGoal
        fat = profile.fatGoal
        targetWeight = profile.targetWeight
        let suggested = calculateSuggestedMacros(dailyCalorieGoal: profile.dailyCalorieGoal, currentWeightKg: profile.currentWeight)
        let matches = suggested.protein == profile.proteinGoal && suggested.carbs == profile.carbGoal && suggested.fat == profile.fatGoal
        mode = matches ? .automatic : .manual
    }

    // MARK: Derived figures

    var weeklyBudget: Double { calculateWeeklyBudget(dailyGoal: dailyGoal) }
    var currentWeight: Double { original.currentWeight }

    var maintenance: Double {
        let bmr = calculateBMR(sex: original.sex, weightKg: original.currentWeight, heightCm: original.height, age: Double(original.age))
        return calculateTDEE(bmr: bmr, activityLevel: original.activityLevel).rounded()
    }

    /// Kilos lost per week at this goal (negative: a surplus).
    var weeklyRate: Double { impliedWeeklyRate(maintenance: maintenance, dailyGoal: dailyGoal) }

    var estimatedDate: Date? {
        weeksToTarget(current: currentWeight, target: targetWeight, weeklyRate: weeklyRate)
            .flatMap { Calendar.current.date(byAdding: .day, value: Int(($0 * 7).rounded(.up)), to: Date()) }
    }

    var energyShare: (protein: Double, carbs: Double, fat: Double) {
        macroEnergyShare(NutritionValues(calories: dailyGoal, protein: protein, carbs: carbs, fat: fat))
    }

    func grams(of kind: MacroKind) -> Double {
        switch kind {
        case .protein: protein
        case .carbs: carbs
        case .fat: fat
        }
    }

    // MARK: Edits

    func adjustGoal(steps: Int) {
        dailyGoal = adjustedDailyGoal(dailyGoal, steps: steps)
        if mode == .automatic { applySuggestedMacros() }
        error = nil
    }

    /// The goal the profile's setup pace gives for the latest weight.
    func recalculate() {
        dailyGoal = recalculatedDailyGoal(for: original)
        if mode == .automatic { applySuggestedMacros() }
        error = nil
    }

    /// Manual mode only: the automatic macros follow the goal and are not editable.
    func adjustMacro(_ kind: MacroKind, by amount: Double) {
        guard mode == .manual else { return }
        let value = max(0, grams(of: kind) + amount)
        switch kind {
        case .protein: protein = value
        case .carbs: carbs = value
        case .fat: fat = value
        }
        error = nil
    }

    func adjustTargetWeight(by amount: Double) {
        targetWeight = ((targetWeight + amount) * 10).rounded() / 10
        error = nil
    }

    private func applySuggestedMacros() {
        let suggested = calculateSuggestedMacros(dailyCalorieGoal: dailyGoal, currentWeightKg: original.currentWeight)
        protein = suggested.protein
        carbs = suggested.carbs
        fat = suggested.fat
    }

    // MARK: Output

    /// Whether anything differs from the stored profile.
    var hasChanges: Bool { makeProfile() != original }

    func makeProfile() -> UserProfile {
        var profile = original
        profile.dailyCalorieGoal = dailyGoal
        profile.proteinGoal = protein
        profile.carbGoal = carbs
        profile.fatGoal = fat
        profile.targetWeight = targetWeight
        return profile
    }

    /// Validates (RM14, weight range) then saves. Returns true on success; on failure `error` says why.
    func save(using repository: any ProfileRepository) -> Bool {
        do throws(DomainError) {
            if case .failure(let failure) = assertValidWeight(targetWeight) { throw failure }
            for value in [(protein, "Protein"), (carbs, "Carbs"), (fat, "Fat")] {
                if case .failure(let failure) = assertNonNegative(value.0, field: value.1) { throw failure }
            }
            _ = try repository.update(makeProfile())
            error = nil
            return true
        } catch {
            self.error = error
            return false
        }
    }
}
