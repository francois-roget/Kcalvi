import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct EntryEditModelTests {
    private func stored(_ env: AppEnvironment) throws -> DiaryEntry {
        try env.diary.create(DiaryEntry(
            date: Date(), mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 100, unit: "g",
            nutrition: .init(calories: 200, protein: 10, carbs: 30, fat: 4), label: "Riz"
        ))
    }

    @Test func `A new quantity rescales the entry and the day totals follow`() throws {
        let env = AppEnvironment.preview()
        let entry = try stored(env)
        let model = EntryEditModel(entry: entry)
        #expect(!model.hasChanges)
        model.quantity = 150
        #expect(model.nutrition.calories == 300)
        #expect(model.save(using: env.diary))
        let saved = try #require(try env.diary.entries(on: Date()).first)
        #expect(saved.id == entry.id && saved.quantity == 150 && saved.nutrition.calories == 300)
    }

    @Test func `Moving to another meal keeps the nutrition`() throws {
        let env = AppEnvironment.preview()
        let model = EntryEditModel(entry: try stored(env))
        model.meal = .dinner
        #expect(model.hasChanges)
        #expect(model.save(using: env.diary))
        let saved = try #require(try env.diary.entries(on: Date()).first)
        #expect(saved.mealType == .dinner && saved.nutrition.calories == 200)
    }

    @Test func `An empty or zero quantity cannot be saved`() throws {
        let env = AppEnvironment.preview()
        let model = EntryEditModel(entry: try stored(env))
        model.quantity = nil
        #expect(!model.isValid && !model.hasChanges)
        model.quantity = 0
        #expect(!model.save(using: env.diary))
        #expect(model.error != nil)
        #expect(try env.diary.entries(on: Date()).first?.quantity == 100)
    }
}
