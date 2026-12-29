import Foundation
import Testing
@testable import Domain

struct ReferenceFoodTests {
    private func food(
        nutrients: [ReferenceNutrient: NutrientValue],
        portions: [ReferencePortion] = []
    ) -> ReferenceFood {
        ReferenceFood(
            id: 7, sourceID: "9101", name: "Riz blanc, cuit", groupName: "féculents", nutrients: nutrients, portions: portions
        )
    }

    @Test func `A missing nutrient reads as missing`() {
        #expect(food(nutrients: [:]).value(.protein) == .missing)
    }

    @Test func `Energy availability decides searchability`() {
        #expect(food(nutrients: [.energyKcal: .measured(130)]).hasEnergy)
        #expect(food(nutrients: [.energyKcal: .measured(0)]).hasEnergy)
        #expect(!food(nutrients: [.energyKcal: .missing]).hasEnergy)
        #expect(!food(nutrients: [:]).hasEnergy)
    }

    @Test func `The copy freezes values per 100 g with the source reference`() {
        let reference = food(
            nutrients: [
                .energyKcal: .measured(130), .protein: .measured(2.7), .carbs: .measured(28),
                .fat: .measured(0.3), .fiber: .measured(0.4), .sugars: .measured(0.1),
            ],
            portions: [ReferencePortion(label: "une assiette", grams: 180), ReferencePortion(label: "une cuillère", grams: 15)]
        )
        let foodID = UUID()
        let copy = reference.makeFood(id: foodID)
        #expect(copy.id == foodID)
        #expect(copy.name == "Riz blanc, cuit")
        #expect(copy.nutrition == NutritionValues(calories: 130, protein: 2.7, carbs: 28, fat: 0.3))
        #expect(copy.fiber == 0.4)
        #expect(copy.sugar == 0.1)
        #expect(copy.referenceQuantity == 100)
        #expect(copy.referenceUnit == "g")
        #expect(copy.category == "féculents")
        #expect(copy.source == "ciqual:9101")
        #expect(copy.barcode == nil)
        #expect(!copy.isFavorite && !copy.isArchived)
        #expect(copy.portions.map(\.label) == ["une assiette", "une cuillère"])
        #expect(copy.portions.map(\.quantity) == [180, 15])
        #expect(copy.portions.map(\.position) == [0, 1])
        #expect(copy.portions.allSatisfy { $0.foodID == foodID && $0.unit == "g" })
    }

    @Test func `Traces and thresholds copy as zero, missing optionals stay nil`() {
        let copy = food(
            nutrients: [
                .energyKcal: .measured(40), .protein: .trace, .carbs: .lessThan(0.5), .fat: .missing,
                .fiber: .missing, .sugars: .trace,
            ]
        ).makeFood()
        #expect(copy.nutrition == NutritionValues(calories: 40, protein: 0, carbs: 0, fat: 0))
        #expect(copy.fiber == nil)
        #expect(copy.sugar == 0)
    }

    @Test func `Missing core values are listed for the verification sheet`() {
        let reference = food(nutrients: [.energyKcal: .measured(40), .protein: .missing, .carbs: .trace])
        #expect(reference.missingCoreValues == [.protein, .fat])
    }

    @Test func `A copied food keeps its values when the reference changes`() {
        var reference = food(nutrients: [.energyKcal: .measured(130), .protein: .measured(2.7), .carbs: .measured(28), .fat: .measured(0.3)])
        let copy = reference.makeFood()
        reference.nutrients[.energyKcal] = .measured(999)
        #expect(copy.nutrition.calories == 130)
    }
}

struct ReferenceEnergyTests {
    private func kcal(
        protein: NutrientValue, carbs: NutrientValue, fat: NutrientValue,
        fiber: NutrientValue = .missing, alcohol: NutrientValue = .measured(0)
    ) -> NutrientValue? {
        ReferenceEnergy.calculatedKcal(protein: protein, carbs: carbs, fat: fat, fiber: fiber, alcohol: alcohol)
    }

    @Test func `EU factors are applied and rounded to a tenth`() {
        // 4 x 16.3 + 4 x 0.83 + 9 x 21.8 = 264.72
        let result = kcal(protein: .measured(16.3), carbs: .measured(0.83), fat: .measured(21.8))
        #expect(result == .calculated(264.7))
        #expect(result?.qualifier == .calculated)
    }

    @Test func `Fibre and alcohol add their own factors`() {
        // 4 x 1 + 4 x 10 + 9 x 2 + 2 x 5 + 7 x 20 = 212
        let result = kcal(protein: .measured(1), carbs: .measured(10), fat: .measured(2), fiber: .measured(5), alcohol: .measured(20))
        #expect(result == .calculated(212))
    }

    @Test func `A missing fibre counts for zero`() {
        #expect(kcal(protein: .measured(10), carbs: .measured(10), fat: .measured(10), fiber: .missing) == .calculated(170))
    }

    @Test func `Traces and thresholds count for zero`() {
        #expect(kcal(protein: .trace, carbs: .lessThan(0.5), fat: .measured(1)) == .calculated(9))
    }

    @Test(arguments: [0, 1, 2, 3])
    func `Nothing is computed when a required nutrient is missing`(missingIndex: Int) {
        var inputs: [NutrientValue] = [.measured(1), .measured(1), .measured(1), .measured(0)]
        inputs[missingIndex] = .missing
        let result = ReferenceEnergy.calculatedKcal(
            protein: inputs[0], carbs: inputs[1], fat: inputs[2], fiber: .missing, alcohol: inputs[3]
        )
        #expect(result == nil)
    }

    @Test func `A spirit without an alcohol value is not turned into zero kcal`() {
        #expect(kcal(protein: .measured(0), carbs: .measured(0), fat: .measured(0), alcohol: .missing) == nil)
    }
}
