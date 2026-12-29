import Testing
@testable import Domain

struct NutrientValueTests {
    @Test(arguments: [
        ("12,3", 12.3),
        ("12.3", 12.3),
        ("  1140 ", 1140),
        ("0", 0),
        ("0,0067", 0.0067),
        ("\u{00A0}59,7\u{00A0}", 59.7),
    ])
    func `A number with a decimal comma or point is measured`(text: String, expected: Double) {
        let value = NutrientValue(ciqualText: text)
        #expect(value?.qualifier == .measured)
        #expect(value?.value == expected)
        #expect(value?.amount == expected)
    }

    @Test func `A measured zero is not a missing value`() {
        let zero = NutrientValue(ciqualText: "0")
        #expect(zero?.qualifier == .measured)
        #expect(zero?.amount == 0)
        #expect(NutrientValue(ciqualText: "-")?.amount == nil)
    }

    @Test(arguments: ["-", "", "   ", " - "])
    func `A dash or an empty cell is missing`(text: String) {
        let value = NutrientValue(ciqualText: text)
        #expect(value == .missing)
        #expect(value?.value == nil)
        #expect(value?.amount == nil)
    }

    @Test(arguments: ["traces", " Traces ", "TRACES"])
    func `Traces are kept as traces and count for zero`(text: String) {
        let value = NutrientValue(ciqualText: text)
        #expect(value == .trace)
        #expect(value?.value == nil)
        #expect(value?.amount == 0)
    }

    @Test(arguments: [("< 0,5", 0.5), ("<0,5", 0.5), ("<  10", 10), (" < 0.05 ", 0.05)])
    func `A threshold keeps its limit but counts for zero`(text: String, limit: Double) {
        let value = NutrientValue(ciqualText: text)
        #expect(value?.qualifier == .lessThan)
        #expect(value?.value == limit)
        #expect(value?.amount == 0)
    }

    @Test(arguments: [
        "abc", "1,2,3", "-5", "+5", "1e3", "12,", ",5", ".5", "< ", "<", "<<1", "< abc", "NaN", "inf",
        "5-10", "[5-10]", "1 000", "1 2", "12 g",
    ])
    func `Any other format is rejected, never guessed`(text: String) {
        #expect(NutrientValue(ciqualText: text) == nil)
    }

    @Test func `A calculated value counts like a measured one`() {
        #expect(NutrientValue.calculated(264.7).amount == 264.7)
        #expect(NutrientValue.calculated(264.7).qualifier == .calculated)
    }

    @Test(arguments: [
        (NutrientQualifier.measured, 12.3 as Double?), (.measured, 0), (.lessThan, 0.5), (.calculated, 264.7),
        (.trace, nil), (.missing, nil),
    ])
    func `A consistent stored pair rebuilds the same value`(qualifier: NutrientQualifier, value: Double?) {
        let rebuilt = NutrientValue(qualifier: qualifier, value: value)
        #expect(rebuilt?.qualifier == qualifier)
        #expect(rebuilt?.value == value)
    }

    @Test(arguments: [
        (NutrientQualifier.measured, nil as Double?), (.measured, -1), (.measured, .nan), (.measured, .infinity),
        (.lessThan, nil), (.calculated, nil), (.trace, 1), (.missing, 0),
    ])
    func `An inconsistent stored pair is rejected`(qualifier: NutrientQualifier, value: Double?) {
        #expect(NutrientValue(qualifier: qualifier, value: value) == nil)
    }
}
