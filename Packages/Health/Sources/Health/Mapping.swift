import Domain
import Foundation
import HealthKit

extension HKQuantitySample {
    /// A body-mass sample as a Domain weight sample (kilograms, whatever unit it was saved in).
    var weightSample: HealthWeightSample {
        HealthWeightSample(id: uuid, date: startDate, kilograms: quantity.doubleValue(for: .gramUnit(with: .kilo)))
    }
}

extension HKWorkout {
    /// A workout as a Domain workout sample. The energy is the workout's own active energy
    /// (`statistics(for:)`, since `totalEnergyBurned` is deprecated); nil when the workout has none.
    var workoutSample: HealthWorkoutSample {
        let energy = statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        return HealthWorkoutSample(
            id: uuid, start: startDate, durationMinutes: duration / 60,
            activeEnergyKcal: energy, activity: HealthActivityCode.code(for: workoutActivityType)
        )
    }
}

/// Stable codes for the workout types, never displayed as is: the app maps each one to a French
/// name from the String Catalog. Anything not listed is "other".
public enum HealthActivityCode {
    public static let all = [
        "running", "walking", "cycling", "swimming", "hiking", "yoga", "strength", "hiit",
        "dance", "rowing", "elliptical", "pilates", "tennis", "football", "basketball", "other",
    ]

    static func code(for type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: "running"
        case .walking: "walking"
        case .cycling: "cycling"
        case .swimming: "swimming"
        case .hiking: "hiking"
        case .yoga: "yoga"
        case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining: "strength"
        case .highIntensityIntervalTraining: "hiit"
        case .socialDance, .cardioDance: "dance"
        case .rowing: "rowing"
        case .elliptical: "elliptical"
        case .pilates: "pilates"
        case .tennis: "tennis"
        case .soccer: "football"
        case .basketball: "basketball"
        default: "other"
        }
    }
}

/// Anchors are saved as archived `HKQueryAnchor` data in the Domain `HealthAnchors`.
enum AnchorCoding {
    static func encode(_ anchor: HKQueryAnchor) -> Data? {
        try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true)
    }

    /// An anchor that cannot be read counts as none: the next sync reads the first-import window
    /// again, and the import is idempotent, so nothing is duplicated.
    static func decode(_ data: Data?) -> HKQueryAnchor? {
        guard let data else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
    }
}
