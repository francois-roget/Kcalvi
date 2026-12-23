/// Meal slots of a day, declared in display order (breakfast, lunch, snack, dinner).
public enum MealType: String, CaseIterable, Sendable, Codable {
    case breakfast, lunch, snack, dinner
}
