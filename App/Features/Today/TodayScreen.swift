import Domain
import SwiftUI

/// Today tab: wires `TodayView` to the profile and the diary.
struct TodayScreen: View {
    @Environment(AppEnvironment.self) private var env
    @State private var entries: [DiaryEntry] = []
    @State private var weekTotals: [DayTotal] = []
    @State private var addRequest: AddRequest?
    @State private var activities: [ActivityEntry] = []
    @State private var streakDays = 0
    #if DEBUG
    // Debug launch arguments `-show-activity` and `-show-weight` open the sheets for screenshots.
    @State private var showActivityForm = ProcessInfo.processInfo.arguments.contains("-show-activity")
    @State private var weightModel: WeightFormModel?
    #else
    @State private var showActivityForm = false
    @State private var weightModel: WeightFormModel?
    #endif
    @State private var activityToDelete: ActivityEntry?
    @State private var yesterdayHasEntries = false
    @State private var toast: LocalizedStringKey?

    private let calendar = Calendar.current

    var body: some View {
        Group {
            if let profile = env.profile {
                TodayView(
                    snapshot: TodaySnapshot(profile: profile, date: Date(), entries: entries, weekTotals: weekTotals, activities: activities, streakDays: streakDays),
                    resume: entries.isEmpty ? QuickResumeCard(
                        canCopy: yesterdayHasEntries,
                        onCopy: copyYesterday,
                        onFavorites: { addRequest = AddRequest(meal: .suggested(at: Date()), filter: .favorites) }
                    ) : nil,
                    onAdd: { addRequest = AddRequest(meal: .suggested(at: Date())) },
                    onAddActivity: { showActivityForm = true },
                    onAddWeight: { weightModel = env.weightFormModel() },
                    // An activity read from Apple Santé is not deleted here: it would come back at the next full read.
                    onSelectActivity: { if $0.source == nil { activityToDelete = $0 } },
                    onAddMeal: { addRequest = AddRequest(meal: $0) }
                )
            }
        }
        .task {
            for await result in env.diary.observeEntries(on: Date()) {
                entries = result
                streakDays = env.currentStreak().current
                yesterdayHasEntries = !((try? env.diary.entries(on: env.dayBefore(Date()))) ?? []).isEmpty
                refreshWeek()
            }
        }
        .task {
            for await result in env.activities.observeEntries(on: Date()) {
                activities = result
                refreshWeek()
            }
        }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("-show-weight") { weightModel = env.weightFormModel() }
        }
        #endif
        .sheet(item: $weightModel) { model in
            WeightEntryView(model: model) { toast = "weight.saved" }
        }
        .sheet(isPresented: $showActivityForm) {
            ActivityFormView { toast = "activity.added" }
        }
        .confirmationDialog(
            Text(verbatim: activityToDelete?.name ?? ""),
            isPresented: Binding(get: { activityToDelete != nil }, set: { if !$0 { activityToDelete = nil } }),
            titleVisibility: .visible, presenting: activityToDelete
        ) { activity in
            Button("journal.delete", role: .destructive) { delete(activity) }
            Button("action.cancel", role: .cancel) {}
        }
        .sheet(item: $addRequest) { request in
            AddEntryView(date: Date(), meal: request.meal, filter: request.filter) { toast = $0 }
        }
        .kToast($toast)
    }

    private func delete(_ activity: ActivityEntry) {
        do throws(DomainError) {
            try env.activities.delete(activity.id)
            toast = "activity.removed"
        } catch {
            toast = LocalizedStringKey(error.localizedText)
        }
    }

    private func copyYesterday() {
        do throws(DomainError) {
            try env.copyEntries(from: env.dayBefore(Date()), to: Date())
            toast = "journal.copied"
        } catch {
            toast = LocalizedStringKey(error.localizedText)
        }
    }

    private func refreshWeek() {
        let start = weekBoundaries(containing: Date(), calendar: calendar).start
        weekTotals = (try? env.dayTotals(from: start, days: 7)) ?? []
    }
}
