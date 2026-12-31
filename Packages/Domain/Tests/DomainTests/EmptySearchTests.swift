import Foundation
import Testing
@testable import Domain

struct EmptySearchTests {
    @Test(arguments: [("  Crème   Fraîche ", "crème fraîche"), ("PISTOLET", "pistolet"), ("00", "00")])
    func `A query is stored lowercased with single spaces`(raw: String, expected: String) {
        #expect(EmptySearch.normalized(raw) == expected)
    }

    @Test(arguments: ["", " ", "a", "!!", "  ?  ", String(repeating: "a", count: 61)])
    func `A query not worth keeping is refused`(raw: String) {
        #expect(EmptySearch.normalized(raw) == nil)
    }

    @Test func `The export has a header, one line per query and no stray separator`() {
        let day = Date(timeIntervalSince1970: 1_798_000_000)
        let text = EmptySearch.csv([EmptySearch(query: "a;b c", count: 3, firstSeen: day, lastSeen: day)])
        let lines = text.split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines[0] == "query;count;first_seen;last_seen")
        #expect(lines[1].split(separator: ";").count == 4)
        #expect(lines[1].hasPrefix("a,b c;3;"))
    }
}
