import Domain
import Testing
@testable import Reference

struct SearchRankingTests {
    private func candidate(_ id: Int, _ name: String, popularity: Int = 0, relevance: Double = -1) -> SearchCandidate {
        SearchCandidate(
            id: id, name: name, normalizedName: FoodTextNormalizer.normalize(name),
            popularity: popularity, relevance: relevance
        )
    }

    private func names(_ candidates: [SearchCandidate], for query: String) -> [String] {
        SearchRanking.rank(candidates, for: query).map(\.name)
    }

    @Test func `A food named by the typed word beats one that only contains it`() {
        let ranked = names([candidate(1, "Son de riz"), candidate(2, "Riz blanc, cru"), candidate(3, "Farine de riz")], for: "riz")
        #expect(ranked.first == "Riz blanc, cru")
    }

    @Test func `A shorter generic label beats a long variant`() {
        let ranked = names([candidate(1, "Carotte, purée, surgelée, cuite"), candidate(2, "Carotte, crue")], for: "carotte")
        #expect(ranked.first == "Carotte, crue")
    }

    @Test func `The exact label wins`() {
        let ranked = names([candidate(1, "Miel d'acacia"), candidate(2, "Miel")], for: "miel")
        #expect(ranked.first == "Miel")
    }

    @Test func `A word typed with its accent separates pâtes from pâté`() {
        let candidates = [candidate(1, "Pâté (aliment moyen)"), candidate(2, "Pâtes sèches, standard, crues")]
        #expect(names(candidates, for: "pâtes").first == "Pâtes sèches, standard, crues")
    }

    @Test func `The base noun can be any typed word`() {
        let candidates = [candidate(1, "Jambon de poulet ou blanc de poulet en tranche"), candidate(2, "Poulet blanc, viande et peau crues")]
        #expect(names(candidates, for: "blanc de poulet").first == "Poulet blanc, viande et peau crues")
    }

    @Test func `Popularity lifts a food among equals`() {
        let candidates = [candidate(1, "Pomme, sèche"), candidate(2, "Pomme, crue", popularity: 100)]
        #expect(names(candidates, for: "pomme").first == "Pomme, crue")
    }

    @Test func `The order is the same on every run`() {
        let candidates = (1...20).map { candidate($0, "Riz variété \($0)") }
        let first = SearchRanking.rank(candidates, for: "riz").map(\.id)
        #expect(SearchRanking.rank(candidates.reversed(), for: "riz").map(\.id) == first)
    }

    @Test func `An empty candidate list stays empty`() {
        #expect(SearchRanking.rank([], for: "riz").isEmpty)
    }
}
