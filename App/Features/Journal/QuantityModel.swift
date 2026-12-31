import Domain
import Foundation

/// State of the quantity sheet. Nutrition is recomputed from the source on every
/// change (RM02) and copied into the diary entry at validation (RM16).
@MainActor @Observable
final class QuantityModel {
    enum Subject {
        case food(Food)
        case recipe(Recipe, perServing: NutritionValues)
    }

    let subject: Subject
    /// Reference-unit quantity for a food, number of servings for a recipe.
    var quantity: Double?
    private(set) var selectedPortion: FoodPortion?
    var addToFavorites = false
    /// Set when the food is a Ciqual copy not yet in the library: it is copied on add (D4).
    let reference: ReferenceNote?

    init(subject: Subject, reference: ReferenceNote? = nil) {
        self.subject = subject
        self.reference = reference
        switch subject {
        case .food(let food):
            addToFavorites = food.isFavorite
            let portions = food.portions.sorted { $0.position < $1.position }
            if let median = portions.isEmpty ? nil : portions[portions.count / 2] {
                selectedPortion = median
                quantity = median.quantity
            } else {
                quantity = food.referenceQuantity
            }
        case .recipe(let recipe, _):
            addToFavorites = recipe.isFavorite
            quantity = 1
        }
    }

    var name: String {
        switch subject {
        case .food(let food): food.name
        case .recipe(let recipe, _): recipe.name
        }
    }

    var unit: String {
        switch subject {
        case .food(let food): food.referenceUnit
        case .recipe: "portion"
        }
    }

    var portions: [FoodPortion] {
        guard case .food(let food) = subject else { return [] }
        return food.portions.sorted { $0.position < $1.position }
    }

    func select(_ portion: FoodPortion) {
        selectedPortion = portion
        quantity = portion.quantity
    }

    /// Typing a quantity by hand detaches it from the quick portion.
    func quantityEdited() {
        if let selectedPortion, quantity != selectedPortion.quantity { self.selectedPortion = nil }
    }

    var nutrition: NutritionValues {
        guard let quantity, quantity > 0 else { return .zero }
        switch subject {
        case .food(let food): return calculateProportionalNutrition(food: food, quantity: quantity)
        case .recipe(_, let perServing): return multiplyNutrition(perServing, factor: quantity)
        }
    }

    var isValid: Bool { (quantity ?? 0) > 0 }

    func makeEntry(date: Date, meal: MealType) -> DiaryEntry? {
        guard let quantity, quantity > 0 else { return nil }
        let source: DiaryEntrySource = switch subject {
        case .food(let food): .food(id: food.id, portionID: selectedPortion?.id)
        case .recipe(let recipe, _): .recipe(id: recipe.id)
        }
        return DiaryEntry(
            date: date, mealType: meal, source: source, quantity: quantity, unit: unit,
            nutrition: nutrition, label: name
        )
    }
}
