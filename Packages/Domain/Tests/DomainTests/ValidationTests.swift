import Foundation
import Testing
@testable import Domain

struct ValidationTests {
    @Test func `RM14 accepts zero and positive values`() {
        #expect(assertNonNegative(0, field: "quantity") == .success(0))
        #expect(assertNonNegative(42, field: "quantity") == .success(42))
    }

    @Test func `RM14 rejects negative values`() {
        #expect(assertNonNegative(-1, field: "quantity") == .failure(.negativeValue(field: "quantity")))
    }

    @Test func `NaN is rejected instead of silently accepted`() {
        // A comma decimal ("82,5") parses to nil/NaN; comparisons with NaN are always false,
        // so without an explicit check it would slip through the range test.
        #expect(assertValidWeight(.nan) == .failure(.invalidNumber(field: "Weight")))
        #expect(assertValidHeight(.nan) == .failure(.invalidNumber(field: "Height")))
        #expect(assertValidAge(0).isFailure)
    }

    @Test func `Accepts valid values and reports bounds when out of range`() {
        #expect(assertValidWeight(82).isSuccess)
        #expect(assertValidHeight(178).isSuccess)
        #expect(assertValidAge(30).isSuccess)
        #expect(assertValidAge(14) == .failure(.outOfRange(field: "Age", min: 15, max: 100)))
    }

    @Test func `RM15 allows deleting a food no recipe uses`() {
        #expect(checkFoodDeletable(foodID: UUID(), usages: []).isSuccess)
    }

    @Test func `RM15 lists each impacted recipe once, in first-seen order`() {
        let food = UUID(), recipe1 = UUID(), recipe2 = UUID()
        let usages = [
            RecipeIngredient(recipeID: recipe1, foodID: food, quantity: 100, unit: "g"),
            RecipeIngredient(recipeID: recipe2, foodID: food, quantity: 50, unit: "g"),
            RecipeIngredient(recipeID: recipe1, foodID: food, quantity: 20, unit: "g"),
            RecipeIngredient(recipeID: UUID(), foodID: UUID(), quantity: 1, unit: "g"),
        ]
        #expect(checkFoodDeletable(foodID: food, usages: usages).failureValue == .foodInUse(recipeIDs: [recipe1, recipe2]))
    }

    @Test func `Error codes are stable keys for the UI`() {
        #expect(DomainError.negativeValue(field: "x").code == "NEGATIVE_VALUE")
        #expect(DomainError.foodInUse(recipeIDs: []).code == "FOOD_IN_USE")
    }
}
