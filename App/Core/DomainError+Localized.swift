import Domain
import Foundation

extension DomainError {
    /// User-facing text built from the stable error case, never from `message`.
    var localizedText: String {
        switch self {
        case .negativeValue: String(localized: "error.negative")
        case .invalidNumber: String(localized: "error.invalid")
        case .outOfRange(_, let min, let max):
            String(localized: "error.range \(Int(min)) \(Int(max))")
        case .foodInUse: String(localized: "error.food_in_use")
        case .notFound: String(localized: "error.not_found")
        case .profileAlreadyExists: String(localized: "error.profile_exists")
        case .storageFailure: String(localized: "error.storage")
        case .referenceUnavailable: String(localized: "error.reference_unavailable")
        case .referenceCorrupt: String(localized: "error.reference_corrupt")
        case .healthUnavailable: String(localized: "error.health_unavailable")
        }
    }
}
