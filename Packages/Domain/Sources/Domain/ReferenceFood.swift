import Foundation

/// Nutrients kept in the embedded reference database (per 100 g).
public enum ReferenceNutrient: String, Sendable, Codable, CaseIterable {
    case energyKcal = "energy_kcal"
    case energyKJ = "energy_kj"
    case protein
    case carbs
    case sugars
    case fat
    case saturatedFat = "saturated_fat"
    case fiber
    case salt
    case water
}

/// A usual portion of a reference food, in grams ("une tranche" = 30 g). Built by hand.
public struct ReferencePortion: Sendable, Equatable {
    public var label: String
    public var grams: Double

    public init(label: String, grams: Double) {
        self.label = label
        self.grams = grams
    }
}

/// A food from the read-only reference database. Never stored by the app: choosing one copies
/// it into the user library (`makeFood`).
public struct ReferenceFood: Sendable, Equatable, Identifiable {
    public static let ciqualSource = "ciqual"

    public var id: Int
    public var source: String
    public var sourceID: String
    public var name: String
    public var groupName: String?
    public var nutrients: [ReferenceNutrient: NutrientValue]
    public var portions: [ReferencePortion]

    public init(
        id: Int,
        source: String = ReferenceFood.ciqualSource,
        sourceID: String,
        name: String,
        groupName: String? = nil,
        nutrients: [ReferenceNutrient: NutrientValue],
        portions: [ReferencePortion] = []
    ) {
        self.id = id
        self.source = source
        self.sourceID = sourceID
        self.name = name
        self.groupName = groupName
        self.nutrients = nutrients
        self.portions = portions
    }

    public func value(_ nutrient: ReferenceNutrient) -> NutrientValue {
        nutrients[nutrient] ?? .missing
    }

    /// Value stored in `Food.source` by the copy, used to find a copy that already exists.
    public var librarySource: String { "\(source):\(sourceID)" }

    /// Foods without any energy value are not searchable (decision Q2/Q11).
    public var hasEnergy: Bool {
        value(.energyKcal).amount != nil
    }

    /// True when the energy was computed by Kcalvi, not provided by the source.
    public var hasCalculatedEnergy: Bool {
        value(.energyKcal).qualifier == .calculated
    }

    /// Macros (and energy) the source does not provide: the verification sheet flags them and
    /// the copy stores 0 for them.
    public var missingCoreValues: [ReferenceNutrient] {
        [.energyKcal, .protein, .carbs, .fat].filter { value($0).amount == nil }
    }

    /// Copy into the user library (decision D4). Traces and thresholds become 0, a missing
    /// macro becomes 0, optional fields stay nil when the source gives nothing. The copy keeps
    /// no pointer to the reference database: later dataset updates never change it (RM16).
    public func makeFood(id foodID: UUID = UUID()) -> Food {
        Food(
            id: foodID,
            name: name,
            nutrition: NutritionValues(
                calories: value(.energyKcal).amount ?? 0,
                protein: value(.protein).amount ?? 0,
                carbs: value(.carbs).amount ?? 0,
                fat: value(.fat).amount ?? 0
            ),
            fiber: value(.fiber).amount,
            sugar: value(.sugars).amount,
            referenceQuantity: 100,
            referenceUnit: "g",
            category: groupName,
            source: librarySource,
            portions: portions.enumerated().map { index, portion in
                FoodPortion(foodID: foodID, label: portion.label, quantity: portion.grams, unit: "g", position: index)
            }
        )
    }
}

/// Energy computed when the source gives none (decision Q11, option b). EU labelling factors:
/// 4 kcal/g protein and carbohydrate, 9 kcal/g fat, 2 kcal/g fibre, 7 kcal/g alcohol.
public enum ReferenceEnergy {
    /// Returns nil unless protein, carbohydrate, fat and alcohol are all known: a missing alcohol
    /// value would turn a spirit into a false 0 kcal. A missing fibre counts for 0 (polyols are
    /// ignored). The result is rounded to 0.1 kcal.
    public static func calculatedKcal(
        protein: NutrientValue,
        carbs: NutrientValue,
        fat: NutrientValue,
        fiber: NutrientValue,
        alcohol: NutrientValue
    ) -> NutrientValue? {
        guard let p = protein.amount, let c = carbs.amount, let f = fat.amount, let a = alcohol.amount else {
            return nil
        }
        let kcal = 4 * p + 4 * c + 9 * f + 2 * (fiber.amount ?? 0) + 7 * a
        return .calculated((kcal * 10).rounded() / 10)
    }
}
