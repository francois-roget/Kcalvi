import Domain
import SwiftUI

/// Weekly budget detail (design 2o): remaining budget, day by day, what is left per day (F20).
struct WeeklyBudgetView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var stats: WeeklyStats?

    private let today = Date()

    var body: some View {
        ScrollView {
            if let stats {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    hero(stats)
                    daysList(stats)
                    tiles(stats)
                    KCard(tone: .info) {
                        Text("budget.info").font(KFont.caption).foregroundStyle(KColor.textPrimary)
                    }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.vertical, 16)
            }
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle("budget.screen.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Any save re-emits: the figures follow edits made elsewhere.
            for await _ in env.diary.observeEntries(on: today) { stats = env.weeklyStats(containing: today) }
        }
    }

    // MARK: Pieces

    private func hero(_ stats: WeeklyStats) -> some View {
        let isOver = stats.remaining < 0
        return KCard(tone: .dark, radius: KRadius.xxxl) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("budget.week \(isoWeekNumber(of: stats.days.first?.date ?? today))")
                    if let first = stats.days.first?.date, let last = stats.days.last?.date {
                        Text("·")
                        Text(first, format: .dateTime.day().month(.abbreviated))
                        Text("→")
                        Text(last, format: .dateTime.day().month(.abbreviated))
                    }
                }
                .font(KFont.bodySm).foregroundStyle(KColor.onDarkMuted)
                if isOver {
                    Text("budget.over \(Text(-stats.remaining, format: .number.precision(.fractionLength(0))))")
                        .font(KFont.stat).foregroundStyle(KColor.terracotta300)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(stats.remaining, format: .number.precision(.fractionLength(0)))
                            .font(KFont.stat).foregroundStyle(.white)
                        Text("budget.available").font(KFont.title).foregroundStyle(.white.opacity(0.55))
                    }
                }
                KProgressBar(value: stats.totalNet, goal: stats.budget, tint: KColor.azure400, height: 8, onDark: true)
                Text("budget.total \(Text(stats.totalNet, format: .number.precision(.fractionLength(0)))) \(Text(stats.budget, format: .number.precision(.fractionLength(0))))")
                    .font(KFont.caption).foregroundStyle(KColor.onDarkMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func daysList(_ stats: WeeklyStats) -> some View {
        KListCard {
            ForEach(stats.days, id: \.date) { day in
                dayRow(day, goal: stats.dailyGoal)
            }
        }
    }

    private func dayRow(_ day: DayTotal, goal: Double) -> some View {
        let name = Text(verbatim: day.date.formatted(.dateTime.weekday(.wide)).localizedCapitalized)
            .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
        let kcal = Text(day.net, format: .number.precision(.fractionLength(0)))
            .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            name.frame(width: typeSize.isAccessibilitySize ? nil : 88, alignment: .leading)
            DayBar(value: day.isLogged ? day.net : 0, goal: goal)
            kcal.frame(minWidth: 44, alignment: .trailing)
            gap(of: day, goal: goal)
                .frame(minWidth: 64, alignment: .trailing)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: KSpace.minTouchTarget)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func gap(of day: DayTotal, goal: Double) -> some View {
        let calendar = Calendar.current
        if calendar.isDateInToday(day.date) {
            status("budget.day.current")
        } else if day.date > today {
            status("budget.day.upcoming")
        } else if !day.isLogged {
            status("budget.day.none")
        } else {
            let delta = day.net - goal
            Text(delta, format: .number.sign(strategy: .always()).precision(.fractionLength(0)))
                .font(KFont.captionBold)
                .foregroundStyle(delta > 0 ? KColor.terracotta600 : KColor.azure600)
        }
    }

    private func status(_ key: LocalizedStringKey) -> some View {
        Text(key).font(KFont.caption).foregroundStyle(KColor.textTertiary)
    }

    private func tiles(_ stats: WeeklyStats) -> some View {
        let perDay = calculateAverageAvailablePerDay(
            remainingBudget: stats.remaining, remainingDays: weekRemainingDays(today: today)
        )
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: KSpace.tileGap))
            : AnyLayout(HStackLayout(spacing: KSpace.tileGap))
        return layout {
            tile("budget.per_day", tone: .accent,
                 value: Text("value.kcal \(Text(max(0, perDay ?? 0), format: .number.precision(.fractionLength(0))))"))
            tile("budget.gap", tone: .warm,
                 value: Text("value.kcal \(Text(stats.cumulativeGap, format: .number.sign(strategy: .always()).precision(.fractionLength(0))))"))
        }
    }

    private func tile(_ label: LocalizedStringKey, tone: KCardTone, value: Text) -> some View {
        KCard(tone: tone) {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(KFont.micro).foregroundStyle(KColor.textSecondary)
                value.font(KFont.tileValue).foregroundStyle(KColor.textPrimary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func isoWeekNumber(of date: Date) -> Int {
        Calendar(identifier: .iso8601).component(.weekOfYear, from: date)
    }
}

/// Day bar scaled on a fixed 2 200 kcal ceiling so days compare at a glance (design 2o).
private struct DayBar: View {
    let value: Double
    let goal: Double
    private let ceiling = 2200.0

    var body: some View {
        Capsule()
            .fill(KColor.sand400)
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(value > goal ? KColor.terracotta600 : KColor.azure600)
                        .frame(width: proxy.size.width * min(max(value / ceiling, 0), 1))
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

#Preview { NavigationStack { WeeklyBudgetView() }.environment(AppEnvironment.preview()) }
