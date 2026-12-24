import Foundation

/// Activity types offered by the quick-entry form. The estimate is a rough average for an adult;
/// the user can always override the resulting calories (F17 stores what the user confirms).
public enum ActivityKind: String, Sendable, CaseIterable, Identifiable {
    case walking, running, cycling, swimming, strength, other

    public var id: String { rawValue }

    /// Average energy burned per minute (kcal/min), from the design handoff (screen 2m).
    public var kcalPerMinute: Double {
        switch self {
        case .walking: 4.7
        case .running: 10.5
        case .cycling: 7.2
        case .swimming: 8.4
        case .strength: 5.5
        case .other: 5
        }
    }
}

/// Estimated calories burned for `minutes` of `kind`. Never negative.
public func estimateCaloriesBurned(kind: ActivityKind, minutes: Double) -> Double {
    max(0, minutes) * kind.kcalPerMinute
}
