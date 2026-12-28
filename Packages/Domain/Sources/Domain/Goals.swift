import Foundation

/// Bounds of the daily calorie goal: below the floor is unsafe, above the ceiling is a typo.
public let dailyGoalRange: ClosedRange<Double> = 1200...5000
public let dailyGoalStep = 50.0
/// Weekly loss rates offered at onboarding; "Recalculate" snaps back to one of them.
public let weeklyPaces: [Double] = [0.25, 0.5, 0.75]

/// The goal moved by `steps` increments of 50 kcal, kept within `dailyGoalRange`.
public func adjustedDailyGoal(_ goal: Double, steps: Int) -> Double {
    min(dailyGoalRange.upperBound, max(dailyGoalRange.lowerBound, goal + Double(steps) * dailyGoalStep))
}

/// Calories as a share of a macro's energy, e.g. protein: 4 kcal per gram.
public func macroEnergyShare(_ macros: NutritionValues) -> (protein: Double, carbs: Double, fat: Double) {
    let total = macros.protein * 4 + macros.carbs * 4 + macros.fat * 9
    guard total > 0 else { return (0, 0, 0) }
    return (macros.protein * 4 / total, macros.carbs * 4 / total, macros.fat * 9 / total)
}

/// Kilos lost per week implied by a daily goal against maintenance (negative: a surplus).
public func impliedWeeklyRate(maintenance: Double, dailyGoal: Double) -> Double {
    (maintenance - dailyGoal) * 7 / 7700
}

/// Weeks needed to go from `current` to `target` at `weeklyRate` kg lost per week, or nil when
/// the pace does not lead there (no deficit, or a deficit while the target is above).
public func weeksToTarget(current: Double, target: Double, weeklyRate: Double) -> Double? {
    let delta = current - target  // positive: weight to lose
    if delta == 0 { return 0 }
    guard delta.sign == weeklyRate.sign, weeklyRate != 0 else { return nil }
    return delta / weeklyRate
}

/// The goal "Recalculate" proposes: maintenance from the current weight, minus the deficit of the
/// pace the profile was set up with (inferred from its start weight, snapped to an offered pace).
public func recalculatedDailyGoal(for profile: UserProfile) -> Double {
    func maintenance(weight: Double) -> Double {
        let bmr = calculateBMR(sex: profile.sex, weightKg: weight, heightCm: profile.height, age: Double(profile.age))
        return calculateTDEE(bmr: bmr, activityLevel: profile.activityLevel).rounded()
    }
    let originalRate = impliedWeeklyRate(maintenance: maintenance(weight: profile.startWeight), dailyGoal: profile.dailyCalorieGoal)
    let pace = weeklyPaces.min { abs($0 - originalRate) < abs($1 - originalRate) } ?? 0.5
    let deficit = calculateDailyDeficit(weeklyRateKg: pace).rounded()
    return calculateDailyCalorieGoal(tdee: maintenance(weight: profile.currentWeight), deficit: deficit)
}
