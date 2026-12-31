import Domain
import Foundation

struct SearchCandidate {
    let id: Int
    let name: String
    let normalizedName: String
    let popularity: Int
    /// Hand-written aliases of the food, as typed (accents kept).
    var aliases: [String] = []
    /// FTS5 `bm25` value: negative, the lower the better.
    let relevance: Double
}

/// Orders the foods matched by a query. Full-text relevance alone ranks "Son de riz" before
/// "Riz blanc, cuit" for "riz", so the score favours a food whose first label segment (its base
/// name in Ciqual: "Riz blanc, cuit" is a rice) starts with what was typed, then short, generic
/// labels, then the hand-set popularity.
enum SearchRanking {
    /// Weights, in points. Kept together so that tuning is one edit.
    enum Weight {
        static let exactName = 1000.0
        /// The label's base noun (its first word, "Riz" in "Riz blanc, cuit") is one of the typed words.
        static let baseNoun = 200.0
        /// ... and it is the first typed word.
        static let baseNounIsFirstWord = 100.0
        /// ... and it is that word whole, not only a prefix of it ("lait" is not "laitue").
        static let baseNounIsWholeWord = 60.0
        /// Per typed word found in the label's first segment.
        static let wordInHead = 60.0
        /// The first segment begins with the typed words, in order.
        static let headStartsWithQuery = 100.0
        static let averageFood = 50.0
        static let accentedWord = 150.0
        static let perExtraToken = 8.0
        static let perComma = 6.0
        static let popularity = 1.5
        /// An alias equals the typed words, accents included ("pâtes" typed, "pâtes" listed).
        static let exactAlias = 900.0
        /// An alias equals the typed words once accents and plurals are folded ("pates" for "pâtes").
        /// Not granted when the typed words carry an accent the alias lacks ("pâté" is not "pâtes").
        static let foldedAlias = 400.0
    }

    static func rank(_ candidates: [SearchCandidate], for query: String) -> [SearchCandidate] {
        let queryTokens = FoodTextNormalizer.tokens(query)
        let queryWords = words(query)
        let scored = candidates.map { (candidate: $0, score: score($0, queryTokens: queryTokens, queryWords: queryWords)) }
        return scored.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if $0.candidate.name.count != $1.candidate.name.count { return $0.candidate.name.count < $1.candidate.name.count }
            return $0.candidate.id < $1.candidate.id
        }.map(\.candidate)
    }

    static func score(_ candidate: SearchCandidate, queryTokens: [String], queryWords: [String]) -> Double {
        var score = 0.0
        if candidate.normalizedName == queryTokens.joined(separator: " ") { score += Weight.exactName }

        let head = FoodTextNormalizer.tokens(String(candidate.name.split(separator: ",", maxSplits: 1).first ?? ""))
        let baseNounIndex = head.first.flatMap { noun in queryTokens.indices.first { matches(noun, queryTokens, at: $0) } }
        if let baseNounIndex {
            score += Weight.baseNoun
            if baseNounIndex == 0 { score += Weight.baseNounIsFirstWord }
            if head.first == queryTokens[baseNounIndex] { score += Weight.baseNounIsWholeWord }
            if candidate.name.lowercased().contains("aliment moyen") { score += Weight.averageFood }
        }
        let wordsInHead = queryTokens.indices.filter { index in head.contains { matches($0, queryTokens, at: index) } }.count
        score += Weight.wordInHead * Double(wordsInHead)
        if startsWith(head, queryTokens) { score += Weight.headStartsWithQuery }

        let nameTokens = candidate.normalizedName.split(separator: " ").count
        score -= Weight.perExtraToken * Double(max(0, nameTokens - queryTokens.count))
        score -= Weight.perComma * Double(candidate.name.filter { $0 == "," }.count)
        score += Weight.popularity * Double(candidate.popularity)
        score += aliasScore(candidate.aliases, queryTokens: queryTokens, queryWords: queryWords)
        score -= candidate.relevance

        // Folding makes "pâtes" and "pâté" the same token: a word typed with its accent breaks the tie.
        let nameWords = Set(words(candidate.name))
        score += Weight.accentedWord * Double(queryWords.filter { nameWords.contains($0) && hasAccent($0) }.count)
        return score
    }

    /// The best credit among the aliases: exact beats folded. A prefix of an alias earns nothing:
    /// the label already answers what is typed so far ("lait" must not favour the alias "laitue").
    private static func aliasScore(_ aliases: [String], queryTokens: [String], queryWords: [String]) -> Double {
        guard !queryTokens.isEmpty else { return 0 }
        var best = 0.0
        for alias in aliases {
            let aliasWords = words(alias)
            if aliasWords == queryWords { return Weight.exactAlias }
            let accentKept = queryWords.allSatisfy { !hasAccent($0) || aliasWords.contains($0) }
            if accentKept, FoodTextNormalizer.tokens(alias) == queryTokens {
                best = Weight.foldedAlias
            }
        }
        return best
    }

    /// True when `token` is the query token at `index` (the last query token also matches as a prefix).
    private static func matches(_ token: String, _ query: [String], at index: Int) -> Bool {
        index == query.count - 1 ? token.hasPrefix(query[index]) : token == query[index]
    }

    /// True when `head` begins with the query tokens, the last one as a prefix.
    private static func startsWith(_ head: [String], _ query: [String]) -> Bool {
        guard !query.isEmpty, head.count >= query.count else { return false }
        for index in query.indices {
            if !matches(head[index], query, at: index) { return false }
        }
        return true
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    private static func hasAccent(_ word: String) -> Bool {
        word.unicodeScalars.contains { $0.value > 127 }
    }
}
