import Domain
import SwiftUI

struct JournalView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var selectedDate = Date()
    @State private var entries: [DiaryEntry] = []
    @State private var weekCalories: [Date: Double] = [:]
    @State private var showAdd = false
    @State private var toDelete: DiaryEntry?
    @State private var toast: LocalizedStringKey?

    private let calendar = Calendar.current

    private var goal: Double { env.profile?.dailyCalorieGoal ?? 0 }
    private var summary: DaySummary { DaySummary(entries: entries, goal: goal) }

    private var weekDays: [Date] {
        let start = weekBoundaries(containing: selectedDate, calendar: calendar).start
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    dayStrip
                    hero
                    if entries.isEmpty {
                        KEmptyState(symbol: "book.closed", title: "journal.empty.title", message: "journal.empty.message")
                    }
                    ForEach(summary.meals) { meal in
                        if !meal.entries.isEmpty { mealSection(meal) }
                    }
                    Text("journal.footnote")
                        .font(.custom(KFont.family, size: 11.5, relativeTo: .caption2).weight(.medium))
                        .foregroundStyle(KColor.textQuaternary)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("tab.journal")
            .navigationSubtitle(Text(selectedDate, format: .dateTime.month(.wide).year()))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("action.add", systemImage: "plus") { showAdd = true }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderedProminent)
                        .tint(KColor.terracotta600)
                }
            }
            .task(id: selectedDate) {
                for await result in env.diary.observeEntries(on: selectedDate) {
                    entries = result
                    refreshWeek()
                }
            }
            .sheet(isPresented: $showAdd) {
                AddEntryView(date: selectedDate, meal: .suggested(at: Date())) { _ in toast = "journal.added" }
            }
            .confirmationDialog(
                "journal.delete.title", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                titleVisibility: .visible, presenting: toDelete
            ) { entry in
                Button("journal.delete", role: .destructive) { delete(entry) }
            } message: { entry in
                Text(verbatim: entry.label)
            }
            .kToast($toast)
        }
    }

    // MARK: Pieces

    private var dayStrip: some View {
        HStack(spacing: 6) {
            ForEach(weekDays, id: \.self) { day in
                let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
                Button { selectedDate = day } label: {
                    VStack(spacing: 4) {
                        Text(day, format: .dateTime.weekday(.narrow))
                            .font(KFont.micro)
                            .foregroundStyle(isSelected ? KColor.onDarkMuted : KColor.textTertiary)
                        Text(day, format: .dateTime.day())
                            .font(.custom(KFont.family, size: 13, relativeTo: .footnote).weight(.heavy))
                            .foregroundStyle(isSelected ? .white : KColor.textPrimary)
                        Circle().fill(dot(for: day)).frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity, minHeight: KSpace.minTouchTarget + 14)
                    .background(isSelected ? KColor.ink800 : KColor.card, in: .kRounded(KRadius.md))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).day().month(.wide)))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func dot(for day: Date) -> Color {
        guard let calories = weekCalories[calendar.startOfDay(for: day)], calories > 0 else { return KColor.sand300 }
        return calories > goal ? KColor.terracotta600 : KColor.azure600
    }

    private var hero: some View {
        KCard(tone: .dark, radius: KRadius.xxxl, padding: EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18)) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedDate, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(KFont.bodySm).foregroundStyle(KColor.onDarkMuted)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(summary.consumed.calories, format: .number.precision(.fractionLength(0)))
                            .font(KFont.stat).foregroundStyle(.white)
                        Text("hero.goal \(Text(goal, format: .number.precision(.fractionLength(0))))")
                            .font(KFont.title).foregroundStyle(.white.opacity(0.55))
                    }
                }
                Spacer()
                if !entries.isEmpty {
                    Text(summary.isOver ? "journal.status.over" : "journal.status.in_target")
                        .font(KFont.captionBold)
                        .foregroundStyle(summary.isOver ? KColor.terracotta300 : KColor.azure400)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.white.opacity(0.1), in: .capsule)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func mealSection(_ meal: DaySummary.Meal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(meal.type.title)
                    .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                    .foregroundStyle(KColor.textSecondary)
                Spacer()
                Text("recipe.total.value \(Text(meal.calories, format: .number.precision(.fractionLength(0))))")
                    .font(KFont.captionBold).foregroundStyle(KColor.textSecondary)
            }
            KListCard {
                ForEach(meal.entries) { entry in
                    Button { toDelete = entry } label: {
                        KListRow(
                            title: Text(verbatim: entry.label),
                            detail: Text("recipe.ingredient.detail \(Text(entry.quantity, format: .number)) \(entry.unit)")
                        ) {
                            HStack(spacing: 3) {
                                Text(entry.nutrition.calories, format: .number.precision(.fractionLength(0)))
                                    .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                                Text("unit.kcal").font(KFont.caption).foregroundStyle(KColor.textTertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Actions

    private func refreshWeek() {
        var totals: [Date: Double] = [:]
        for day in weekDays {
            let dayEntries = (try? env.diary.entries(on: day)) ?? []
            totals[calendar.startOfDay(for: day)] = calculateConsumedCalories(dayEntries)
        }
        weekCalories = totals
    }

    private func delete(_ entry: DiaryEntry) {
        do throws(DomainError) {
            try env.diary.delete(entry.id)
            toast = "journal.removed"
        } catch {
            toast = LocalizedStringKey(error.localizedText)
        }
    }
}

#Preview { JournalView().environment(AppEnvironment.preview()) }
