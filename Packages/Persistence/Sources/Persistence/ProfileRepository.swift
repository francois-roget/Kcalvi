import Domain
import Foundation
import SwiftData

@MainActor
public protocol ProfileRepository {
    /// The profile, or nil while onboarding is incomplete.
    func current() throws(DomainError) -> UserProfile?
    func observe() -> AsyncStream<UserProfile?>
    /// Fails with `.profileAlreadyExists` if one exists: the profile is a singleton.
    func create(_ profile: UserProfile) throws(DomainError) -> UserProfile
    func update(_ profile: UserProfile) throws(DomainError) -> UserProfile
    /// Deletes the profile so onboarding can restart from scratch.
    func reset() throws(DomainError)
}

@MainActor
public final class LocalProfileRepository: ProfileRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func current() throws(DomainError) -> UserProfile? {
        try context.fetchOrThrow(FetchDescriptor<UserProfileModel>()).first?.toDomain()
    }

    public func observe() -> AsyncStream<UserProfile?> {
        observeChanges(owner: self) { try $0.current() }
    }

    public func create(_ profile: UserProfile) throws(DomainError) -> UserProfile {
        let existing = try context.fetchOrThrow(FetchDescriptor<UserProfileModel>())
        guard existing.isEmpty else { throw .profileAlreadyExists }
        let created = UserProfileModel(profile)
        context.insert(created)
        try context.saveOrRollback()
        return created.toDomain()
    }

    public func update(_ profile: UserProfile) throws(DomainError) -> UserProfile {
        guard let record = try context.fetchOrThrow(FetchDescriptor<UserProfileModel>()).first else {
            throw .notFound(entity: "UserProfile")
        }
        record.apply(profile)
        try context.saveOrRollback()
        return record.toDomain()
    }

    public func reset() throws(DomainError) {
        for record in try context.fetchOrThrow(FetchDescriptor<UserProfileModel>()) {
            context.delete(record)
        }
        try context.saveOrRollback()
    }
}
