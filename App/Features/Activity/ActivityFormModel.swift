import Domain
import Foundation
import Persistence

/// Draft state of the activity form (F17). Pure logic, no SwiftUI.
@MainActor @Observable
final class ActivityFormModel {
    enum Field: Hashable { case minutes, calories, name }

    static let quickDurations: [Double] = [15, 30, 45, 60]

    private(set) var kind: ActivityKind = .walking
    private(set) var minutes: Double? = 30
    /// Set when the user types their own calories; cleared whenever the estimate inputs change.
    private(set) var manualCalories: Double?
    var customName = ""
    private(set) var errors: [Field: DomainError] = [:]

    var estimate: Double { estimateCaloriesBurned(kind: kind, minutes: minutes ?? 0) }

    /// What will be saved: the user's own figure, else the estimate, in whole kilocalories.
    var calories: Double { (manualCalories ?? estimate).rounded() }

    /// Name stored on the entry: the kind's label, or the typed name for "other".
    var name: String {
        if kind == .other {
            let typed = customName.trimmingCharacters(in: .whitespaces)
            if !typed.isEmpty { return typed }
        }
        return String(localized: kind.title)
    }

    func select(_ kind: ActivityKind) {
        self.kind = kind
        manualCalories = nil
    }

    func setMinutes(_ value: Double?) {
        minutes = value
        manualCalories = nil
    }

    func setCalories(_ value: Double?) {
        manualCalories = value
    }

    /// The entry to save, or nil with `errors` filled.
    func makeEntry(on date: Date) -> ActivityEntry? {
        var found: [Field: DomainError] = [:]
        if let minutes, case .failure(let error) = assertNonNegative(minutes, field: "duration") { found[.minutes] = error }
        if calories < 0 {
            found[.calories] = .negativeValue(field: "caloriesBurned")
        } else if calories == 0 {
            found[.calories] = .invalidNumber(field: "caloriesBurned")
        }
        errors = found
        guard found.isEmpty else { return nil }
        return ActivityEntry(date: date, name: name, durationMinutes: minutes ?? 0, caloriesBurned: calories)
    }

    /// Saves the activity. Returns true on success; on failure `errors` explains why.
    func save(using repository: any ActivityRepository, on date: Date = Date()) -> Bool {
        guard let entry = makeEntry(on: date) else { return false }
        do throws(DomainError) {
            _ = try repository.create(entry)
            return true
        } catch {
            errors[.calories] = error
            return false
        }
    }
}
