import Domain
import Foundation
import SwiftUI

extension MealType {
    var title: LocalizedStringKey {
        switch self {
        case .breakfast: "meal.breakfast"
        case .lunch: "meal.lunch"
        case .snack: "meal.snack"
        case .dinner: "meal.dinner"
        }
    }

    /// Meal that fits the time of day, used to preselect the add flow.
    static func suggested(at date: Date, calendar: Calendar = .current) -> MealType {
        switch calendar.component(.hour, from: date) {
        case ..<10: .breakfast
        case 10..<15: .lunch
        case 15..<18: .snack
        default: .dinner
        }
    }
}
