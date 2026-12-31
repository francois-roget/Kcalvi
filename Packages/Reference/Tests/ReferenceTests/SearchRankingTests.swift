import Domain
import Testing
@testable import Reference

struct SearchRankingTests {
    private func candidate(
        _ id: Int, _ name: String, popularity: Int = 0, aliases: [String] = [], relevance: Double = -1
    ) -> SearchCandidate {
        SearchCandidate(
            id: id, name: name, normalizedName: FoodTextNormalizer.normalize(name),
            popularity: popularity, aliases: aliases, relevance: relevance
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

    @Test func `An exact alias puts a food first even when its label does not start with the word`() {
        let candidates = [
            candidate(1, "Pomme de terre, cuite (aliment moyen)"),
            candidate(2, "Pomme, chair sans peau, crue (aliment moyen)", aliases: ["pomme"]),
        ]
        #expect(names(candidates, for: "pomme").first == "Pomme, chair sans peau, crue (aliment moyen)")
    }

    @Test func `An alias finds a food whose label has none of the typed words`() {
        let candidates = [candidate(1, "Crème 30% MG, épaisse, rayon frais", aliases: ["crème fraîche"])]
        #expect(names(candidates, for: "creme fraiche") == ["Crème 30% MG, épaisse, rayon frais"])
    }

    @Test func `A folded alias counts less than an exact one`() {
        let pasta = candidate(1, "Pâtes sèches, cuites", aliases: ["pates"])
        let other = candidate(2, "Pates fraîches", aliases: ["pâtes"])
        let exact = SearchRanking.score(pasta, queryTokens: ["pate"], queryWords: ["pates"])
        let folded = SearchRanking.score(other, queryTokens: ["pate"], queryWords: ["pates"])
        #expect(exact - folded >= SearchRanking.Weight.exactAlias - SearchRanking.Weight.foldedAlias - 100)
    }

    @Test func `A typed accent that the alias lacks cancels the folded alias (pâté is not pâtes)`() {
        let candidates = [
            candidate(1, "Pâtes sèches, cuites", popularity: 95, aliases: ["pâtes", "pates"]),
            candidate(2, "Pâté (aliment moyen)"),
        ]
        #expect(names(candidates, for: "pâté").first == "Pâté (aliment moyen)")
        #expect(names(candidates, for: "pates").first == "Pâtes sèches, cuites")
        #expect(names(candidates, for: "pâtes").first == "Pâtes sèches, cuites")
    }

    @Test func `The start of an alias earns nothing, so lait does not favour laitue`() {
        let candidates = [
            candidate(1, "Laitue, crue", popularity: 70, aliases: ["salade", "laitue"]),
            candidate(2, "Lait entier, UHT", popularity: 60, aliases: ["lait entier"]),
        ]
        #expect(names(candidates, for: "lait").first == "Lait entier, UHT")
    }

    @Test func `Popularity orders foods that match equally`() {
        let candidates = [candidate(1, "Riz long, cru"), candidate(2, "Riz rond, cru", popularity: 40)]
        #expect(names(candidates, for: "riz").first == "Riz rond, cru")
    }
}
