import Foundation
@testable import Domain

/// Floating-point comparison (the JS suite relied on exact decimal literals).
func isClose(_ a: Double, _ b: Double, tolerance: Double = 1e-9) -> Bool {
    abs(a - b) <= tolerance
}

func isClose(_ a: NutritionValues, _ b: NutritionValues, tolerance: Double = 1e-9) -> Bool {
    isClose(a.calories, b.calories, tolerance: tolerance)
        && isClose(a.protein, b.protein, tolerance: tolerance)
        && isClose(a.carbs, b.carbs, tolerance: tolerance)
        && isClose(a.fat, b.fat, tolerance: tolerance)
}

let rice = Food(
    name: "Riz",
    nutrition: NutritionValues(calories: 130, protein: 2.7, carbs: 28, fat: 0.3),
    referenceQuantity: 100,
    referenceUnit: "g"
)

func diaryEntry(_ nutrition: NutritionValues) -> DiaryEntry {
    DiaryEntry(date: .now, mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 1, unit: "g", nutrition: nutrition, label: "x")
}

extension Result {
    var isSuccess: Bool { if case .success = self { true } else { false } }
    var isFailure: Bool { !isSuccess }
    var failureValue: Failure? { if case .failure(let error) = self { error } else { nil } }
}
