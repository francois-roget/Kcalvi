import Foundation

/// Errors raised by domain rules. `message` is an English technical fallback (logs, tests)
/// and must never be displayed: the UI builds user-facing text from `code` plus the
/// structured fields, through the String Catalog.
public enum DomainError: Error, Sendable, Equatable {
    case negativeValue(field: String)
    case invalidNumber(field: String)
    case outOfRange(field: String, min: Double, max: Double)
    case foodInUse(recipeIDs: [UUID])
    case notFound(entity: String)
    case profileAlreadyExists
    /// The storage layer failed; `reason` is a technical description for logs only.
    case storageFailure(reason: String)
    /// The read-only reference database cannot be opened or queried; `reason` is for logs only.
    case referenceUnavailable(reason: String)
    /// The reference database opened but its content or schema version is not usable.
    case referenceCorrupt(reason: String)
    /// Apple Health cannot be read (not available on this device, or the query failed); `reason` is for logs only.
    case healthUnavailable(reason: String)

    /// Stable key the UI maps to a localized string.
    public var code: String {
        switch self {
        case .negativeValue: "NEGATIVE_VALUE"
        case .invalidNumber: "INVALID_NUMBER"
        case .outOfRange: "OUT_OF_RANGE"
        case .foodInUse: "FOOD_IN_USE"
        case .notFound: "NOT_FOUND"
        case .profileAlreadyExists: "PROFILE_ALREADY_EXISTS"
        case .storageFailure: "STORAGE_FAILURE"
        case .referenceUnavailable: "REFERENCE_UNAVAILABLE"
        case .referenceCorrupt: "REFERENCE_CORRUPT"
        case .healthUnavailable: "HEALTH_UNAVAILABLE"
        }
    }

    public var message: String {
        switch self {
        case .negativeValue(let field): "\(field) must not be negative"
        case .invalidNumber(let field): "\(field) is not a valid number"
        case .outOfRange(let field, let min, let max): "\(field) must be between \(min) and \(max)"
        case .foodInUse: "This food is used by one or more recipes"
        case .notFound(let entity): "\(entity) not found"
        case .profileAlreadyExists: "A profile already exists"
        case .storageFailure(let reason): "Storage failure: \(reason)"
        case .referenceUnavailable(let reason): "Reference database unavailable: \(reason)"
        case .referenceCorrupt(let reason): "Reference database unusable: \(reason)"
        case .healthUnavailable(let reason): "Apple Health unavailable: \(reason)"
        }
    }
}
