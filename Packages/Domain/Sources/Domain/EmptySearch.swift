import Foundation

/// A food search that found nothing, kept on the device only (decision Q9) so the owner can see
/// which words the reference database and its aliases miss. Never sent anywhere.
public struct EmptySearch: Sendable, Equatable {
    public static let minimumLength = 2
    public static let maximumLength = 60

    /// The typed words, lowercased and with single spaces.
    public var query: String
    public var count: Int
    public var firstSeen: Date
    public var lastSeen: Date

    public init(query: String, count: Int, firstSeen: Date, lastSeen: Date) {
        self.query = query
        self.count = count
        self.firstSeen = firstSeen
        self.lastSeen = lastSeen
    }

    /// The text to store for a typed query, or nil when it is not worth keeping: too short, too
    /// long (a pasted sentence), or without a letter or digit.
    public static func normalized(_ raw: String) -> String? {
        let words = raw.lowercased().split(whereSeparator: \.isWhitespace)
        let text = words.joined(separator: " ")
        guard text.count >= minimumLength, text.count <= maximumLength,
              text.contains(where: { $0.isLetter || $0.isNumber })
        else { return nil }
        return text
    }

    /// Semicolon-separated lines for the owner's export: query, count, first and last day.
    public static func csv(_ searches: [EmptySearch]) -> String {
        let day = Date.ISO8601FormatStyle().year().month().day()
        let header = "query;count;first_seen;last_seen"
        let rows = searches.map { search in
            let query = search.query.replacingOccurrences(of: ";", with: ",")
            return "\(query);\(search.count);\(search.firstSeen.formatted(day));\(search.lastSeen.formatted(day))"
        }
        return ([header] + rows).joined(separator: "\n") + "\n"
    }
}
