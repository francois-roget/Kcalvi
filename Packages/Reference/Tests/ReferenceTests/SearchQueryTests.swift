import Testing
@testable import Reference

struct SearchQueryTests {
    @Test(arguments: [
        ("riz", "\"riz\"*"),
        ("riz cuit", "\"riz\" AND \"cuit\"*"),
        ("blanc de poulet", "\"blanc\" AND \"poulet\"*"),
        ("Crème Fraîche", "\"creme\" AND \"fraiche\"*"),
        ("œufs", "\"oeuf\"*"),
        ("huile d'olive", "\"huile\" AND \"olive\"*"),
    ])
    func `Every word is required and the last one is a prefix`(text: String, expected: String) {
        #expect(SearchQuery.match(for: text) == expected)
    }

    @Test(arguments: ["", "   ", "de la", "\"", "*", "-", "()"])
    func `Nothing to search gives no query`(text: String) {
        #expect(SearchQuery.match(for: text) == nil)
    }

    @Test(arguments: ["poulet\" OR \"x", "poulet*", "NEAR(a b)", "-riz", "a AND b OR c", "col:riz", "^riz", "riz\"; DROP TABLE food; --"])
    func `Search syntax typed by the user never reaches the query`(text: String) throws {
        let match = try #require(SearchQuery.match(for: text))
        // Only quoted words, "AND" between them and one trailing "*".
        let stripped = match.replacingOccurrences(of: " AND ", with: " ")
        #expect(stripped.allSatisfy { $0.isLetter || $0.isNumber || $0 == "\"" || $0 == "*" || $0 == " " })
        #expect(match.filter { $0 == "*" }.count == 1 && match.hasSuffix("*"))
        #expect(match.filter { $0 == "\"" }.count.isMultiple(of: 2))
    }
}
