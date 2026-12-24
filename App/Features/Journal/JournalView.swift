import Domain
import SwiftUI

struct JournalView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var selectedDate = Date()
    @State private var entries: [DiaryEntry] = []
    @State private var activities: [ActivityEntry] = []
    @State private var message: Encouragement?
    /// Per day of the strip: nil = nothing logged, otherwise whether net calories exceed the goal.
    @State private var weekOver: [Date: Bool] = [:]
    #if DEBUG
    @State private var addRequest: AddRequest? = ProcessInfo.processInfo.arguments.contains("-show-add")
        ? AddRequest(meal: .dinner, filter: .recents) : nil
    #else
    @State private var addRequest: AddRequest?
    #endif
    #if DEBUG
    // Debug launch arguments `-show-calendar` and `-show-add` open the sheets for screenshots.
    @State private var showCalendar = ProcessInfo.processInfo.arguments.contains("-show-calendar")
    #else
    @State private var showCalendar = false
    #endif
    @State private var selectedEntry: DiaryEntry?
    @State private var editing: DiaryEntry?
    @State private var previousDayHasEntries = false
    @State private var toast: LocalizedStringKey?

    private let calendar = Calendar.current

    private var goal: Double { env.profile?.dailyCalorieGoal ?? 0 }
    private var summary: DaySummary {
        DaySummary(entries: entries, goal: goal, burned: calculateBurnedCalories(activities))
    }

    private var weekDays: [Date] {
        let start = weekBoundaries(containing: selectedDate, calendar: calendar).start
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    weekNavigation
                    dayStrip
                    hero
                    if let message { EncouragementBanner(message: message) }
                    if entries.isEmpty {
                        KEmptyState(symbol: "book.closed", title: "journal.empty.title", message: "journal.empty.message")
                        QuickResumeCard(
                            canCopy: previousDayHasEntries,
                            copyTitle: calendar.isDateInToday(selectedDate) ? "resume.copy_yesterday" : "resume.copy_previous",
                            onCopy: copyPreviousDay,
                            onFavorites: { addRequest = AddRequest(meal: .suggested(at: Date()), filter: .favorites) }
                        )
                    }
                    ForEach(summary.meals) { meal in
                        if !meal.entries.isEmpty { mealSection(meal) }
                    }
                    if !entries.isEmpty {
                        Text("journal.footnote")
                            .font(.custom(KFont.family, size: 11.5, relativeTo: .caption2).weight(.medium))
                            .foregroundStyle(KColor.textQuaternary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("tab.journal")
            .navigationSubtitle(Text(selectedDate, format: .dateTime.month(.wide).year()))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("calendar.open", systemImage: "calendar") { showCalendar = true }
                        .labelStyle(.iconOnly)
                        .tint(KColor.azure600)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("action.add", systemImage: "plus") { addRequest = AddRequest(meal: .suggested(at: Date())) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderedProminent)
                        .tint(KColor.terracotta600)
                }
            }
            .task(id: selectedDate) {
                for await result in env.diary.observeEntries(on: selectedDate) {
                    entries = result
                    previousDayHasEntries = !((try? env.diary.entries(on: env.dayBefore(selectedDate))) ?? []).isEmpty
                    refreshWeek()
                }
            }
            .task(id: selectedDate) {
                for await result in env.activities.observeEntries(on: selectedDate) {
                    activities = result
                    refreshWeek()
                }
            }
            .sheet(item: $addRequest) { request in
                AddEntryView(date: selectedDate, meal: request.meal, filter: request.filter) { toast = $0 }
            }
            .sheet(item: $editing) { entry in
                EntryEditSheet(entry: entry) { toast = "journal.edited" }
            }
            .sheet(isPresented: $showCalendar) {
                MonthCalendarSheet(selected: selectedDate) { selectedDate = $0 }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .confirmationDialog(
                Text(verbatim: selectedEntry?.label ?? ""),
                isPresented: Binding(get: { selectedEntry != nil }, set: { if !$0 { selectedEntry = nil } }),
                titleVisibility: .visible, presenting: selectedEntry
            ) { entry in
                Button("journal.edit") { editing = entry }
                Button("journal.duplicate") { duplicate(entry, on: selectedDate) }
                if !calendar.isDateInToday(selectedDate) {
                    Button("journal.copy_today") { duplicate(entry, on: Date()) }
                }
                Button("journal.delete", role: .destructive) { delete(entry) }
                Button("action.cancel", role: .cancel) {}
            }
            .kToast($toast)
        }
    }

    // MARK: Pieces

    /// F28: step week by week, and jump back to today once away from it.
    private var weekNavigation: some View {
        HStack {
            Button("journal.week.previous", systemImage: "chevron.left") { moveWeek(-1) }
            Spacer()
            if !calendar.isDateInToday(selectedDate) {
                Button("calendar.today") { selectedDate = Date() }
                    .buttonStyle(.k(.ghost, size: .medium))
            }
            Spacer()
            Button("journal.week.next", systemImage: "chevron.right") { moveWeek(1) }
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(KColor.azure600)
        .buttonStyle(.plain)
        .frame(minHeight: KSpace.minTouchTarget)
    }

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
        guard let isOver = weekOver[calendar.startOfDay(for: day)] else { return KColor.sand300 }
        return isOver ? KColor.terracotta600 : KColor.azure600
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
                    Button { selectedEntry = entry } label: {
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
        var status: [Date: Bool] = [:]
        for day in weekDays {
            let dayEntries = (try? env.diary.entries(on: day)) ?? []
            guard calculateConsumedCalories(dayEntries) > 0 else { continue }
            let burned = calculateBurnedCalories((try? env.activities.entries(on: day)) ?? [])
            status[calendar.startOfDay(for: day)] = isOverGoal(
                net: calculateNetCalories(consumed: calculateConsumedCalories(dayEntries), burned: burned), goal: goal
            )
        }
        weekOver = status
        if let week = env.weeklyStats(containing: selectedDate) {
            let day = DayTotal(date: calendar.startOfDay(for: selectedDate), consumed: summary.consumed, burned: summary.burned)
            message = encouragement(day: day, dailyGoal: goal, week: week)
        }
    }

    private func moveWeek(_ weeks: Int) {
        selectedDate = calendar.date(byAdding: .day, value: 7 * weeks, to: selectedDate) ?? selectedDate
    }

    private func duplicate(_ entry: DiaryEntry, on day: Date) {
        do throws(DomainError) {
            _ = try env.diary.create(entry.duplicated(on: day))
            toast = "journal.duplicated"
        } catch {
            toast = LocalizedStringKey(error.localizedText)
        }
    }

    private func copyPreviousDay() {
        do throws(DomainError) {
            try env.copyEntries(from: env.dayBefore(selectedDate), to: selectedDate)
            toast = "journal.copied"
        } catch {
            toast = LocalizedStringKey(error.localizedText)
        }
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
