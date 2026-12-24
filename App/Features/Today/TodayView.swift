import Domain
import SwiftUI

struct TodayView: View {
    var snapshot: TodaySnapshot = .sample
    /// Shown under the meals on an empty day.
    var resume: QuickResumeCard?
    var onAdd: () -> Void = {}
    var onAddMeal: (MealType) -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: KSpace.blockGap) {
                    KHeroCard(
                        consumed: snapshot.consumed, goal: snapshot.goal,
                        burned: snapshot.burned, remaining: snapshot.remaining
                    )
                    macros
                    mealsSection
                    if let resume { resume }
                    WeeklyBudgetCard(
                        days: snapshot.weekDays, consumed: snapshot.weekConsumed, budget: snapshot.weekBudget
                    )
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("today.title \(snapshot.firstName)")
            .navigationSubtitle(Text(snapshot.date, format: .dateTime.weekday(.wide).day().month(.wide)))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if snapshot.streakDays > 0 {
                ToolbarItem(placement: .topBarTrailing) {
                    Label("today.streak \(snapshot.streakDays)", systemImage: "flame.fill")
                        .labelStyle(.titleAndIcon)
                        .font(KFont.captionBold)
                        .foregroundStyle(KColor.terracotta600)
                }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("action.add", systemImage: "plus", action: onAdd)
                        .labelStyle(.iconOnly)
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

    private func detail(for meal: TodaySnapshot.Meal) -> Text {
        meal.detail.map { Text($0) } ?? Text("meal.empty")
    }
}

#Preview("Aujourd'hui") { TodayView() }
#Preview("XXL", traits: .fixedLayout(width: 393, height: 1500)) {
    TodayView().dynamicTypeSize(.xxxLarge)
}
