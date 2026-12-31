import Domain
import Foundation
import Observation
import Persistence
import Reference

/// Results of a Ciqual search, shown in a growing page: ten rows first, then ten more per tap.
@MainActor @Observable
final class ReferenceSearchModel {
    static let pageSize = 10
    static let maxResults = 50

    struct Key: Hashable {
        let query: String
        let limit: Int
    }

    private(set) var results: [ReferenceFood] = []
    private(set) var hasMore = false
    private(set) var failure: DomainError?
    private(set) var limit = pageSize
    /// Sources (`ReferenceFood.librarySource`) of the results already in the user library.
    private(set) var inLibrary: Set<String> = []

    func key(for query: String) -> Key {
        Key(query: query.trimmingCharacters(in: .whitespacesAndNewlines), limit: limit)
    }

    func showMore() { limit = min(limit + Self.pageSize, Self.maxResults) }
    func resetLimit() { limit = Self.pageSize }

    /// Runs one search. A cancelled run (the query changed) leaves the state untouched.
    func run(_ key: Key, repository: any FoodReferenceRepository, foods: any FoodRepository) async {
        guard !key.query.isEmpty else {
            results = []
            hasMore = false
            failure = nil
            inLibrary = []
            return
        }
        do throws(DomainError) {
            let found = try await repository.search(key.query, limit: key.limit + 1)
            guard !Task.isCancelled else { return }
            results = Array(found.prefix(key.limit))
            hasMore = found.count > key.limit && key.limit < Self.maxResults
            failure = nil
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            hasMore = false
            failure = error
        }
        refreshLibrary(foods: foods)
    }

    /// Re-reads which results are already copied (after an add).
    func refreshLibrary(foods: any FoodRepository) {
        inLibrary = Set(results.map(\.librarySource).filter { (try? foods.findBySource($0)) != nil })
    }

    /// Counts the search in the local log once it has stayed empty for `delay` (a query still being
    /// typed is cancelled by the next keystroke and never counted). `alsoEmpty` says whether
    /// everything else on the screen (the user's own foods and recipes) found nothing too.
    func recordIfStillEmpty(
        _ key: Key, delay: Duration = .seconds(2), alsoEmpty: () -> Bool, log: any SearchLogRepository
    ) async {
        guard !key.query.isEmpty else { return }
        try? await Task.sleep(for: delay)
        guard !Task.isCancelled, results.isEmpty, failure == nil, alsoEmpty() else { return }
        try? log.recordEmpty(query: key.query, at: Date())
    }
}
