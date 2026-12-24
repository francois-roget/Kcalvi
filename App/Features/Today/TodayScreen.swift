import Domain
import SwiftUI

/// Today tab: wires `TodayView` to the profile and the diary.
struct TodayScreen: View {
    @Environment(AppEnvironment.self) private var env
    @State private var entries: [DiaryEntry] = []
    @State private var weekEntries: [[DiaryEntry]] = Array(repeating: [], count: 7)
    @State private var addMeal: MealType?
    @State private var toast: LocalizedStringKey?

    private let calendar = Calendar.current

    var body: some View {
        Group {
            if let profile = env.profile {
                TodayView(
                    snapshot: TodaySnapshot(profile: profile, date: Date(), entries: entries, weekEntries: weekEntries),
                    onAdd: { addMeal = .suggested(at: Date()) },
                    onAddMeal: { addMeal = $0 }
                )
            }
        }
        .task {
            for await result in env.diary.observeEntries(on: Date()) {
                entries = result
                refreshWeek()
            }
        }
        .sheet(item: $addMeal) { meal in
            AddEntryView(date: Date(), meal: meal) { _ in toast = "journal.added" }
        }
        .kToast($toast)
    }

    private func refreshWeek() {
        let start = weekBoundaries(containing: Date(), calendar: calendar).start
        weekEntries = (0..<7).map { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return [] }
            return (try? env.diary.entries(on: day)) ?? []
        }
    }
}
