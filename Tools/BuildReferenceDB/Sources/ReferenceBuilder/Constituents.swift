import Domain

/// The Ciqual constituents kept in the embedded database, with the code and unit they must
/// have in the constituents file. The check on the unit protects against a future edition that
/// renumbers or changes a constituent: the build stops instead of mixing units.
struct Constituent {
    let nutrient: ReferenceNutrient
    let code: String
    /// Unit as written in the constituent name, e.g. "(g/100 g)".
    let unitMarker: String
    /// Unit stored in the `nutrient` table.
    let unit: String
}

enum Constituents {
    static let kept: [Constituent] = [
        Constituent(nutrient: .energyKcal, code: "328", unitMarker: "(kcal/100 g)", unit: "kcal"),
        Constituent(nutrient: .energyKJ, code: "327", unitMarker: "(kJ/100 g)", unit: "kJ"),
        Constituent(nutrient: .protein, code: "25000", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .carbs, code: "31000", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .sugars, code: "32000", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .fat, code: "40000", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .saturatedFat, code: "40302", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .fiber, code: "34100", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .salt, code: "10004", unitMarker: "(g/100 g)", unit: "g"),
        Constituent(nutrient: .water, code: "400", unitMarker: "(g/100 g)", unit: "g"),
    ]

    /// Read at build time only, for the energy formula; not stored.
    static let alcoholCode = "60000"
    static let alcoholUnitMarker = "(g/100 g)"
}
