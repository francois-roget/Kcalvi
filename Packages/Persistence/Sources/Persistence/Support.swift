import Domain
import Foundation
import SwiftData

extension ModelContext {
    /// Saves and converts any storage error to a `DomainError`, rolling back the pending
    /// changes so a failed write never leaves half-applied state in the context.
    func saveOrRollback() throws(DomainError) {
        do {
            try save()
        } catch {
            rollback()
            throw .storageFailure(reason: String(describing: error))
        }
    }

    func fetchOrThrow<M: PersistentModel>(_ descriptor: FetchDescriptor<M>) throws(DomainError) -> [M] {
        do {
            return try fetch(descriptor)
        } catch {
            throw .storageFailure(reason: String(describing: error))
        }
    }
}

/// Emits `fetch(owner)` once immediately and again after every save in the process, so a
/// screen stays current without manual invalidation. Fetch errors skip the emission (the
/// next successful save re-emits) instead of ending the stream.
///
/// `owner` (the repository) is held weakly: the stream ends as soon as it is gone, so a
/// forgotten stream can never read a context whose container has been released.
@MainActor
func observeChanges<Owner: AnyObject & Sendable, T: Sendable>(
    owner: Owner,
    _ fetch: @escaping @MainActor (Owner) throws -> T
) -> AsyncStream<T> {
    AsyncStream { continuation in
        let task = Task { @MainActor [weak owner] in
            // Subscribe before the first fetch so no save can fall in the gap between them.
            let saves = NotificationCenter.default.notifications(named: ModelContext.didSave)
            @MainActor func emit() -> Bool {
                guard !Task.isCancelled, let owner else { return false }
                if let value = try? fetch(owner) { continuation.yield(value) }
                return true
            }
            guard emit() else { return continuation.finish() }
            for await _ in saves {
                guard emit() else { break }
            }
            continuation.finish()
        }
        continuation.onTermination = { _ in task.cancel() }
    }
}
