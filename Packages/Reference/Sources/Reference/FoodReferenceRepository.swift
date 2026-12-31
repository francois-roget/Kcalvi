import Domain

/// Which dataset the embedded database holds, for the "Sources de données" screen.
public struct ReferenceEdition: Sendable, Equatable {
    public let name: String
    public let edition: String
    /// ISO date of the source files (YYYY-MM-DD).
    public let date: String
    public let sourceURL: String
    public let foodCount: Int
}

/// Read-only access to the reference food database. Foods are never stored by the app: the
/// caller copies the chosen one into the user library (`ReferenceFood.makeFood`).
public protocol FoodReferenceRepository: Sendable {
    /// Foods matching `query`, best first. An empty query (or one made only of stop words)
    /// returns nothing; the query is never interpreted as search syntax.
    func search(_ query: String, limit: Int) async throws(DomainError) -> [ReferenceFood]
    /// Fails with `.notFound` for an unknown id.
    func find(id: Int) async throws(DomainError) -> ReferenceFood
    func edition() async throws(DomainError) -> ReferenceEdition
}
