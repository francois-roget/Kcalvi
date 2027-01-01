import Domain
import SwiftUI

struct TodayView: View {
    @State private var showBadges = false
    var snapshot: TodaySnapshot = .sample
    /// Shown under the meals on an empty day.
    var resume: QuickResumeCard?
    var onAdd: () -> Void = {}
    var onAddActivity: () -> Void = {}
    var onAddWeight: () -> Void = {}
    var onSelectActivity: (ActivityEntry) -> Void = { _ in }
    var onAddMeal: (MealType) -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: KSpace.blockGap) {
                    KHeroCard(
                        consumed: snapshot.consumed, goal: snapshot.goal,
                        burned: snapshot.burned, remaining: snapshot.remaining,
                        isEmptyDay: snapshot.meals.allSatisfy { $0.kcal == nil }
                    )
                    if let message = snapshot.encouragement { EncouragementBanner(message: message) }
                    macros
                    mealsSection
                    activitySection
                    if let resume { resume }
                    NavigationLink {
                        WeeklyBudgetView()
                    } label: {
                        WeeklyBudgetCard(
                            days: snapshot.weekDays, consumed: snapshot.weekConsumed, budget: snapshot.weekBudget
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("today.title \(snapshot.firstName)")
            .navigationSubtitle(Text(snapshot.date, format: .dateTime.weekday(.wide).day().month(.wide)))
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(isPresented: $showBadges) { BadgesScreen() }
            .toolbar {
                if snapshot.streakDays > 0 {
                    ToolbarItem(placement: .topBarTrailing) {
                        // The streak opens the badges screen (design 2p). An HStack rather than a Label:
                        // the toolbar would render a Label icon-only and tinted.
                        Button { showBadges = true } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                Text("today.streak \(snapshot.streakDays)")
                            }
                            .font(KFont.captionBold)
                            .foregroundStyle(KColor.terracotta600)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text("today.streak.hint"))
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("today.add.meal", systemImage: "fork.knife", action: onAdd)
                        Button("today.add.activity", systemImage: "figure.walk", action: onAddActivity)
                        Button("today.add.weight", systemImage: "scalemass", action: onAddWeight)
                    } label: {
                        Label("action.add", systemImage: "plus").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(KColor.terracotta600)
                }
            }
        }
    }

    @ViewBuilder private var macros: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: KSpace.tileGap))
            : AnyLayout(HStackLayout(spacing: KSpace.tileGap))
        layout {
            ForEach(snapshot.macros, id: \.kind) { macro in
                KMacroTile(kind: macro.kind, value: macro.value, goal: macro.goal)
            }
        }
    }

    private var mealsSection: some View {
        KListCard {
            ForEach(snapshot.meals) { meal in
                Button { onAddMeal(meal.type) } label: {
                KListRow(title: Text(meal.type.title), detail: detail(for: meal)) {
                    if let kcal = meal.kcal {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(kcal, format: .number)
                                .font(KFont.rowTitle)
                                .foregroundStyle(KColor.textPrimary)
                            Text("unit.kcal")
                                .font(KFont.caption)
                                .foregroundStyle(KColor.textTertiary)
                        }
                    } else {
                        Text("meal.add")
                            .font(KFont.action)
                            .foregroundStyle(KColor.azure600)
                    }
                }
                }
                .buttonStyle(.plain)
            }
        }
    }


    /// Duration, plus the Apple Santé mark on an imported activity.
    private func activityDetail(_ activity: ActivityEntry) -> Text? {
        let minutes = activity.durationMinutes > 0 ? Text("activity.minutes \(Int(activity.durationMinutes))") : nil
        guard activity.source != nil else { return minutes }
        guard let minutes else { return Text("health.badge") }
        return Text("health.badge.with \(minutes)")
    }

    /// RM05: today's activities, then a row to add one.
    private var activitySection: some View {
        KListCard {
            ForEach(snapshot.activities) { activity in
                Button { onSelectActivity(activity) } label: {
                    KListRow(
                        title: Text(verbatim: activity.name),
                        detail: activityDetail(activity)
                    ) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(activity.caloriesBurned, format: .number.precision(.fractionLength(0)))
                                .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                            Text("unit.kcal").font(KFont.caption).foregroundStyle(KColor.textTertiary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            Button(action: onAddActivity) {
                KListRow(title: Text("today.activity.title"), detail: snapshot.activities.isEmpty ? Text("today.activity.empty") : nil) {
                    Text("meal.add").font(KFont.action).foregroundStyle(KColor.azure600)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func detail(for meal: TodaySnapshot.Meal) -> Text {
        meal.detail.map { Text($0) } ?? Text("meal.empty")
    }
}

#Preview("Aujourd'hui") { TodayView() }
#Preview("XXL", traits: .fixedLayout(width: 393, height: 1500)) {
    TodayView().dynamicTypeSize(.xxxLarge)
}
