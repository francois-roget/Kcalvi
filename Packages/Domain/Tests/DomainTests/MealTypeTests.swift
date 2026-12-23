import Testing
@testable import Domain

struct MealTypeTests {
    @Test func `Meals are declared in display order`() {
        #expect(MealType.allCases == [.breakfast, .lunch, .snack, .dinner])
    }
}
