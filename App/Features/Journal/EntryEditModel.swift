import Domain
import Foundation
import Persistence

/// Draft state of the diary entry editor (F14): the quantity eaten and the meal. The nutrition
/// shown is the entry's own frozen values scaled to the new quantity (RM16).
@MainActor @Observable
final class EntryEditModel {
    let entry: DiaryEntry
    var quantity: Double?
    var meal: MealType
    private(set) var error: DomainError?

    init(entry: DiaryEntry) {
        self.entry = entry
        quantity = entry.quantity
        meal = entry.mealType
    }

    var edited: DiaryEntry? { entry.resized(quantity: quantity ?? 0, meal: meal) }
    var nutrition: NutritionValues { edited?.nutrition ?? .zero }
    var isValid: Bool { edited != nil }
    var hasChanges: Bool { edited.map { $0 != entry } ?? false }

    /// Saves the edit. Returns true on success; on failure `error` says why.
    func save(using repository: any DiaryRepository) -> Bool {
        guard let edited else {
            error = .negativeValue(field: "Quantity")
            return false
        }
        do throws(DomainError) {
            _ = try repository.update(edited)
            return true
        } catch {
            self.error = error
            return false
        }
    }
}
