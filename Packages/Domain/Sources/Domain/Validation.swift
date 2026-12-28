import Foundation

/// RM14: values must not be negative.
public func assertNonNegative(_ value: Double, field: String) -> Result<Double, DomainError> {
    value < 0 ? .failure(.negativeValue(field: field)) : .success(value)
}

private func assertInRange(_ value: Double, field: String, range: ClosedRange<Double>) -> Result<Double, DomainError> {
    // NaN fails every comparison, so it must be rejected explicitly.
    if value.isNaN { return .failure(.invalidNumber(field: field)) }
    if !range.contains(value) {
        return .failure(.outOfRange(field: field, min: range.lowerBound, max: range.upperBound))
    }
    return .success(value)
}

/// Onboarding input bounds (not specified in the product documents).
public func assertValidAge(_ age: Double) -> Result<Double, DomainError> {
    assertInRange(age, field: "Age", range: 15...100)
}

public func assertValidHeight(_ heightCm: Double) -> Result<Double, DomainError> {
    assertInRange(heightCm, field: "Height", range: 100...250)
}

public func assertValidWeight(_ weightKg: Double) -> Result<Double, DomainError> {
    assertInRange(weightKg, field: "Weight", range: 30...300)
}

/// RM15: a food used by recipes cannot be deleted; returns the impacted recipes (unique,
/// in first-seen order).
public func checkFoodDeletable(foodID: UUID, usages: [RecipeIngredient]) -> Result<Void, DomainError> {
    var seen = Set<UUID>()
    let impacted = usages
        .filter { $0.foodID == foodID }
        .map(\.recipeID)
        .filter { seen.insert($0).inserted }
    return impacted.isEmpty ? .success(()) : .failure(.foodInUse(recipeIDs: impacted))
}
