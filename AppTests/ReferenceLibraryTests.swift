import Domain
import Testing
@testable import Kcalvi

@MainActor
struct ReferenceLibraryTests {
    private func reference(kcal: NutrientValue = .measured(155), fat: NutrientValue = .measured(0.7)) -> ReferenceFood {
        ReferenceFood(
            id: 9100, sourceID: "9100", name: "Riz blanc, cuit",
            nutrients: [.energyKcal: kcal, .protein: .measured(3.15), .carbs: .measured(33.2), .fat: fat]
        )
    }

    @Test func `A reference food is copied into the library once`() throws {
        let env = AppEnvironment.preview()
        let first = try env.addToLibrary(reference().makeFood())
        let second = try env.addToLibrary(reference().makeFood())

        #expect(first.id == second.id)
        #expect(try env.foods.search("Riz blanc").count == 1)
        #expect(first.source == "ciqual:9100")
    }

    @Test func `An archived copy does not block a new one`() throws {
        let env = AppEnvironment.preview()
        let first = try env.addToLibrary(reference().makeFood())
        try env.foods.archive(first.id)

        let again = try env.addToLibrary(reference().makeFood())
        #expect(again.id != first.id)
    }

    @Test func `The notice flags a calculated energy and missing values`() {
        let plain = ReferenceNote(reference())
        #expect(!plain.hasCalculatedEnergy && !plain.hasMissingValues)

        let calculated = ReferenceNote(reference(kcal: .calculated(264.7)))
        #expect(calculated.hasCalculatedEnergy)

        let missing = ReferenceNote(reference(fat: .missing))
        #expect(missing.hasMissingValues)
    }

    @Test func `The search shows ten rows, then ten more, and marks copies already in the library`() async throws {
        let env = AppEnvironment.preview()
        let model = ReferenceSearchModel()

        await model.run(model.key(for: "riz"), repository: env.reference, foods: env.foods)
        #expect(model.results.count == ReferenceSearchModel.pageSize)
        #expect(model.hasMore)

        model.showMore()
        await model.run(model.key(for: "riz"), repository: env.reference, foods: env.foods)
        #expect(model.results.count == 2 * ReferenceSearchModel.pageSize)

        let first = try #require(model.results.first)
        try env.addToLibrary(first.makeFood())
        model.refreshLibrary(foods: env.foods)
        #expect(model.inLibrary == [first.librarySource])

        model.resetLimit()
        await model.run(model.key(for: "   "), repository: env.reference, foods: env.foods)
        #expect(model.results.isEmpty && !model.hasMore)
    }

    @Test func `The page never grows past the maximum`() {
        let model = ReferenceSearchModel()
        for _ in 0..<10 { model.showMore() }
        #expect(model.limit == ReferenceSearchModel.maxResults)
    }
}
