import SwiftUI

/// The three macronutrients with their SF Symbol, tint and localized name.
enum MacroKind: CaseIterable {
    case protein, carbs, fat

    /// SF Symbol names. To be checked in the SF Symbols app (see tasks/todo.md).
    var symbol: String {
        switch self {
        case .protein: "fish.fill"
        case .carbs: "carrot.fill"
        case .fat: "drop.fill"
        }
    }

    var tint: Color {
        switch self {
        case .protein: KColor.azure600
        case .carbs: KColor.terracotta600
        case .fat: KColor.olive500
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .protein: "macro.protein"
        case .carbs: "macro.carbs"
        case .fat: "macro.fat"
        }
    }
}
