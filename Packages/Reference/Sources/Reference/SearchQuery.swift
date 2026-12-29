import Domain

enum SearchQuery {
    /// FTS5 MATCH expression for a user query: every word is required, the last one is a prefix
    /// (incremental typing). Words are normalized by `FoodTextNormalizer` and always quoted, so
    /// nothing the user types can act as FTS5 syntax. Nil when there is nothing to search.
    static func match(for text: String) -> String? {
        let tokens = FoodTextNormalizer.tokens(text)
        guard let last = tokens.last else { return nil }
        let required = tokens.dropLast().map(quoted)
        return (required + [quoted(last) + "*"]).joined(separator: " AND ")
    }

    private static func quoted(_ token: String) -> String {
        "\"" + token.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
