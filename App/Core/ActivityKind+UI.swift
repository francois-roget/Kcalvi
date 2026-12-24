import Domain
import Foundation

extension ActivityKind {
    var title: LocalizedStringResource {
        switch self {
        case .walking: "activity.walking"
        case .running: "activity.running"
        case .cycling: "activity.cycling"
        case .swimming: "activity.swimming"
        case .strength: "activity.strength"
        case .other: "activity.other"
        }
    }

    var symbol: String {
        switch self {
        case .walking: "figure.walk"
        case .running: "figure.run"
        case .cycling: "figure.outdoor.cycle"
        case .swimming: "figure.pool.swim"
        case .strength: "dumbbell.fill"
        case .other: "figure.mixed.cardio"
        }
    }
}
