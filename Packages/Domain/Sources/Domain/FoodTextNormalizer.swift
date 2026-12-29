import Foundation

/// Normalizes food names for search. The reference database builder and the app MUST use this
/// same function (it indexes names with it and normalizes queries with it), otherwise search
/// breaks silently.
///
/// Steps: lowercase, `œ`/`æ` expanded, diacritics removed, split on anything that is not a
/// letter or a digit, culinary stop words dropped, simple French plural folded.
///
/// Known limitation: folding is lossy, so "pâtes" and "pâté" both become "pate". Ranking and
/// aliases (not this function) are responsible for telling them apart.
public enum FoodTextNormalizer {
    /// Words with no discriminating value in a food name. "sans" is deliberately absent:
    /// "sans sel" differs from "avec sel" in Ciqual.
    static let stopWords: Set<String> = [
        "de", "du", "des", "d", "la", "le", "les", "l", "au", "aux", "a", "et", "en", "ou", "avec",
    ]

    /// Words that end in `s` without being plurals and would otherwise be cut ("sans" to "san", "doux" to "dou",
    /// "pois" to "poi", which a prefix search would then mix up with "poire").
    static let invariantWords: Set<String> = ["sans", "mais", "pois", "gras", "doux", "roux", "noix"]

    /// Minimum length for a trailing `s` or `x` to be treated as a plural mark.
    static let minimumPluralLength = 4

    public static func tokens(_ text: String) -> [String] {
        var result: [String] = []
        for word in foldedWords(text) where !stopWords.contains(word) {
            result.append(singular(word))
        }
        return result
    }

    /// Tokens joined by single spaces; the value stored in the search index.
    public static func normalize(_ text: String) -> String {
        tokens(text).joined(separator: " ")
    }

    private static func foldedWords(_ text: String) -> [String] {
        let lowered = text.lowercased()
            .replacingOccurrences(of: "œ", with: "oe")
            .replacingOccurrences(of: "æ", with: "ae")
        var words: [String] = []
        var current = ""
        for scalar in lowered.decomposedStringWithCanonicalMapping.unicodeScalars {
            if scalar.properties.generalCategory == .nonspacingMark { continue }
            if scalar.properties.isAlphabetic || scalar.properties.numericType != nil {
                current.unicodeScalars.append(scalar)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty { words.append(current) }
        return words
    }

    private static func singular(_ word: String) -> String {
        guard !invariantWords.contains(word), word.count >= minimumPluralLength, let last = word.last, last == "s" || last == "x" else {
            return word
        }
        // "ss" is never a plural mark ("grass"): keeps the fold stable on its own output.
        if word.hasSuffix("ss") { return word }
        return String(word.dropLast())
    }
}
