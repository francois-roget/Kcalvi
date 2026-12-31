import Domain
import Foundation
import SwiftData

/// Searches that found nothing, kept on the device so the owner can export them and extend the
/// aliases (decision Q9). Nothing here is ever sent over the network.
@MainActor
public protocol SearchLogRepository {
    /// Counts one more empty search for `query` (normalized by `EmptySearch.normalized`); a query
    /// not worth keeping is ignored.
    func recordEmpty(query: String, at date: Date) throws(DomainError)
    /// Most frequent first, then most recent.
    func allEmpty() throws(DomainError) -> [EmptySearch]
    func clearEmpty() throws(DomainError)
}

@MainActor
public final class LocalSearchLogRepository: SearchLogRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func recordEmpty(query: String, at date: Date = .now) throws(DomainError) {
        guard let text = EmptySearch.normalized(query) else { return }
        let existing = try context.fetchOrThrow(FetchDescriptor<EmptySearchModel>(predicate: #Predicate { $0.query == text }))
        if let row = existing.first {
            row.count += 1
            row.lastSeen = max(row.lastSeen, date)
        } else {
            context.insert(EmptySearchModel(query: text, at: date))
        }
        try context.saveOrRollback()
    }

    public func allEmpty() throws(DomainError) -> [EmptySearch] {
        try context.fetchOrThrow(FetchDescriptor<EmptySearchModel>())
            .map { $0.toDomain() }
            .sorted { ($0.count, $0.lastSeen) > ($1.count, $1.lastSeen) }
    }

    public func clearEmpty() throws(DomainError) {
        for row in try context.fetchOrThrow(FetchDescriptor<EmptySearchModel>()) { context.delete(row) }
        try context.saveOrRollback()
    }
}
