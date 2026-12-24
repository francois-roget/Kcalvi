import Domain
import Foundation
import Persistence

/// Draft state of the create/edit food form. Pure logic, no SwiftUI.
@MainActor @Observable
final class FoodFormModel {
    enum Field: Hashable { case name, calories, protein, carbs, fat, portion(UUID) }

    enum Reference: CaseIterable {
        case per100g, per100ml, perUnit

        var quantity: Double { self == .perUnit ? 1 : 100 }
        var unit: String {
            switch self {
            case .per100g: "g"
            case .per100ml: "ml"
            case .perUnit: "unité"
            }
        }
    }

    struct PortionDraft: Identifiable, Equatable {
        var id = UUID()
        var label = ""
        var quantity: Double?
    }

    private let original: Food?

    var name = ""
    var reference: Reference = .per100g
    var calories: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var portions: [PortionDraft] = []
    var isFavorite = false
    private(set) var errors: [Field: DomainError] = [:]
    private(set) var deleteError: DomainError?
    /// Set when a delete was refused because recipes use the food (RM15): how many.
    var usedInRecipes: Int?
    /// The food written by the last successful `save`, so a caller can use it right away.
    private(set) var savedFood: Food?

    var isEditing: Bool { original != nil }

    init(editing food: Food? = nil, initialName: String = "") {
        original = food
        guard let food else {
            name = initialName
            return
        }
        name = food.name
        reference = food.referenceUnit == "ml" ? .per100ml : (food.referenceUnit == "g" ? .per100g : .perUnit)
        calories = food.nutrition.calories
        protein = food.nutrition.protein
        carbs = food.nutrition.carbs
        fat = food.nutrition.fat
        isFavorite = food.isFavorite
        portions = food.portions
            .sorted { $0.position < $1.position }
            .map { PortionDraft(id: $0.id, label: $0.label, quantity: $0.quantity) }
    }

    // MARK: Preview

    /// Nutrition for the first portion (or the reference quantity when there is none).
    var preview: (quantity: Double, nutrition: NutritionValues)? {
        guard let calories else { return nil }
        let food = Food(
            name: name,
            nutrition: NutritionValues(calories: calories, protein: protein ?? 0, carbs: carbs ?? 0, fat: fat ?? 0),
            referenceQuantity: reference.quantity, referenceUnit: reference.unit
        )
        let quantity = portions.first?.quantity ?? reference.quantity
        guard quantity > 0 else { return nil }
        return (quantity, calculateProportionalNutrition(food: food, quantity: quantity))
    }

    // MARK: Portions

    func addPortion() { portions.append(PortionDraft()) }
    func removePortions(at offsets: IndexSet) { portions.remove(atOffsets: offsets) }

    // MARK: Validation and output

    /// Returns the food to save, or nil with `errors` filled.
    func makeFood() -> Food? {
        var found: [Field: DomainError] = [:]
        if name.trimmingCharacters(in: .whitespaces).isEmpty { found[.name] = .invalidNumber(field: "Name") }
        check(.calories, calories, required: true, into: &found)
        check(.protein, protein, required: false, into: &found)
        check(.carbs, carbs, required: false, into: &found)
        check(.fat, fat, required: false, into: &found)

        let id = original?.id ?? UUID()
        var savedPortions: [FoodPortion] = []
        for (index, draft) in portions.enumerated() {
            guard let quantity = draft.quantity, quantity > 0,
                  !draft.label.trimmingCharacters(in: .whitespaces).isEmpty
            else {
                found[.portion(draft.id)] = .invalidNumber(field: "Portion")
                continue
            }
            savedPortions.append(FoodPortion(
                id: draft.id, foodID: id, label: draft.label.trimmingCharacters(in: .whitespaces),
                quantity: quantity, unit: reference.unit, position: index
            ))
        }
        errors = found
        guard found.isEmpty, let calories else { return nil }

        var food = original ?? Food(
            id: id, name: "", nutrition: .zero, referenceQuantity: reference.quantity, referenceUnit: reference.unit
        )
        food.name = name.trimmingCharacters(in: .whitespaces)
        food.nutrition = NutritionValues(calories: calories, protein: protein ?? 0, carbs: carbs ?? 0, fat: fat ?? 0)
        food.referenceQuantity = reference.quantity
        food.referenceUnit = reference.unit
        food.isFavorite = isFavorite
        food.portions = savedPortions
        return food
    }

    private func check(_ field: Field, _ value: Double?, required: Bool, into found: inout [Field: DomainError]) {
        guard let value else {
            if required { found[field] = .invalidNumber(field: "Value") }
            return
        }
        if case .failure(let error) = assertNonNegative(value, field: "Value") { found[field] = error }
    }

    /// Saves the food. Returns true on success; on failure `errors` explains why.
    func save(using repository: any FoodRepository) -> Bool {
        guard let food = makeFood() else { return false }
        do throws(DomainError) {
            savedFood = isEditing ? try repository.update(food) : try repository.create(food)
            return true
        } catch {
            errors[.name] = error
            return false
        }
    }

    /// Deletes the edited food (RM15: refused while a recipe uses it).
    func delete(using repository: any FoodRepository) -> Bool {
        guard let original else { return false }
        do throws(DomainError) {
            try repository.delete(original.id)
            return true
        } catch {
            if case .foodInUse(let recipeIDs) = error {
                usedInRecipes = Set(recipeIDs).count
                deleteError = nil
            } else {
                deleteError = error
            }
            return false
        }
    }

    /// RM15's safe alternative: the food leaves the library but stays in recipes and history.
    func archive(using repository: any FoodRepository) -> Bool {
        guard let original else { return false }
        do throws(DomainError) {
            try repository.archive(original.id)
            return true
        } catch {
            deleteError = error
            return false
        }
    }
}
