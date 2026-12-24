import Domain
import SwiftUI

extension BadgeType {
    var title: LocalizedStringResource {
        switch self {
        case .dailyGoalMet: "badge.daily_goal.title"
        case .spotOn: "badge.spot_on.title"
        case .journalComplete: "badge.journal.title"
        case .activeDay: "badge.active.title"
        case .weeklyBudgetRespected: "badge.weekly.title"
        case .perfectWeek: "badge.perfect.title"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .dailyGoalMet: "badge.daily_goal.detail"
        case .spotOn: "badge.spot_on.detail"
        case .journalComplete: "badge.journal.detail"
        case .activeDay: "badge.active.detail"
        case .weeklyBudgetRespected: "badge.weekly.detail"
        case .perfectWeek: "badge.perfect.detail"
        }
    }

    var symbol: String {
        switch self {
        case .dailyGoalMet: "target"
        case .spotOn: "star.fill"
        case .journalComplete: "pencil.and.list.clipboard"
        case .activeDay: "figure.run"
        case .weeklyBudgetRespected: "trophy.fill"
        case .perfectWeek: "sparkles"
        }
    }

    /// Weekly badges use the warm accent, daily ones the cool one.
    var tint: Color { isWeekly ? KColor.terracotta600 : KColor.azure600 }
    var tintBackground: Color { isWeekly ? KColor.terracotta100 : KColor.azure100 }
}
