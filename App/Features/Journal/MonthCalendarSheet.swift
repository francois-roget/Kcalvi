import Domain
import SwiftUI

/// F28/F29: pick any day; days that hold at least one entry carry a check mark.
struct MonthCalendarSheet: View {
    let selected: Date
    var onSelect: (Date) -> Void

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var month: Date
    @State private var filledDays: Set<Date> = []

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2  // weeks run Monday to Sunday (RM12)
        return calendar
    }

    init(selected: Date, onSelect: @escaping (Date) -> Void) {
        self.selected = selected
        self.onSelect = onSelect
        let calendar = Calendar.current
        _month = State(initialValue: calendar.dateInterval(of: .month, for: selected)?.start ?? selected)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                header
                weekdayRow
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                        if let day { cell(day) } else { Color.clear.frame(height: 50) }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.top, 8)
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("calendar.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("calendar.today") { choose(Date()) }
                }
            }
            .task(id: month) { loadFilledDays() }
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack {
            Button("calendar.previous", systemImage: "chevron.left") { shift(-1) }
            Spacer()
            Text(month, format: .dateTime.month(.wide).year())
                .font(KFont.title).foregroundStyle(KColor.textPrimary)
            Spacer()
            Button("calendar.next", systemImage: "chevron.right") { shift(1) }
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(KColor.azure600)
        .buttonStyle(.plain)
    }

    private var weekdayRow: some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols  // index 0 is Sunday
        return HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { index in
                Text(symbols[(index + 1) % 7])
                    .font(KFont.micro).foregroundStyle(KColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private func cell(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let isFilled = filledDays.contains(calendar.startOfDay(for: day))
        return Button { choose(day) } label: {
            VStack(spacing: 3) {
                Text(day, format: .dateTime.day())
                    .font(.custom(KFont.family, size: 14, relativeTo: .subheadline).weight(.heavy))
                    .foregroundStyle(isSelected ? .white : (calendar.isDateInToday(day) ? KColor.azure600 : KColor.textPrimary))
                if isFilled {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(isSelected ? KColor.azure400 : KColor.azure600)
                } else {
                    Circle().fill(isSelected ? KColor.onDarkMuted : KColor.sand300).frame(width: 4, height: 4)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isSelected ? KColor.ink800 : KColor.card, in: .kRounded(KRadius.md))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(isFilled ? Text("calendar.filled") : Text(verbatim: ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Data

    /// One entry per grid cell: leading blanks up to the first weekday, then each day of the month.
    private var cells: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let days = calendar.range(of: .day, in: .month, for: month)
        else { return [] }
        let offset = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
        let dates = days.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: interval.start) }
        return Array(repeating: nil, count: offset) + dates.map { Optional($0) }
    }

    private func shift(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month) ?? month
    }

    private func choose(_ day: Date) {
        onSelect(day)
        dismiss()
    }

    private func loadFilledDays() {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return }
        filledDays = (try? env.diary.daysWithEntries(from: interval.start, to: interval.end)) ?? []
    }
}

#Preview { MonthCalendarSheet(selected: Date()) { _ in }.environment(AppEnvironment.preview()) }
