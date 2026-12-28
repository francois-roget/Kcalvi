import Domain
import Foundation

extension AppEnvironment {
    func dayBefore(_ date: Date, days: Int = 1, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -days, to: date) ?? date
    }

    /// F15: copies the entries of `source` onto `target`, keeping their meals. With `meal`, only
    /// that meal is copied. Each copy keeps its frozen values (RM16). Returns the number copied.
    @discardableResult
    func copyEntries(from source: Date, meal: MealType? = nil, to target: Date) throws(DomainError) -> Int {
        let originals = try diary.entries(on: source).filter { meal == nil || $0.mealType == meal }
        for entry in originals {
            _ = try diary.create(entry.duplicated(on: target))
        }
        return originals.count
    }
}
