import Domain
import SwiftUI

/// Progress tab (design 2d). Weight part for now; calories and badges arrive with sprints 6 and 7.
struct ProgressScreen: View {
    enum Range: Int, CaseIterable, Identifiable {
        case days30 = 30, days90 = 90
        var id: Int { rawValue }
    }

    @Environment(AppEnvironment.self) private var env
    @State private var range: Range = .days30
    @State private var weighings: [WeightEntry] = []
    @State private var weightModel: WeightFormModel?
    /// The last five weeks, oldest first; the last one is the current week.
    @State private var weeks: [WeeklyStats] = []
    @State private var badges: [Badge] = []
    @State private var showSettings = false
    @State private var toast: LocalizedStringKey?

    private var inRange: [WeightEntry] {
        let since = Calendar.current.date(byAdding: .day, value: -range.rawValue, to: Date()) ?? .distantPast
        return weighings.filter { $0.date >= since }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    Picker("progress.range", selection: $range) {
                        Text("progress.range.30").tag(Range.days30)
                        Text("progress.range.90").tag(Range.days90)
                    }
                    .pickerStyle(.segmented)
                    if let profile = env.profile { hero(profile) }
                    weekStats
                    weeksChart
                    badgesSection
                    if !weighings.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("weight.last")
                                .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                                .foregroundStyle(KColor.textSecondary)
                            KListCard {
                                ForEach(weighings.prefix(4)) { WeighingRow(entry: $0) }
                            }
                        }
                    }
                    Button("weight.record") { weightModel = env.weightFormModel() }
                        .buttonStyle(.k(.primary))
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("tab.progress")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("settings.title")
                }
            }
            .navigationDestination(isPresented: $showSettings) { SettingsScreen() }
            .task {
                for await result in env.weights.observeAll() { weighings = result }
            }
            .task {
                for await result in env.badges.observeAll() { badges = result }
            }
            .task {
                // Any save re-emits: the figures follow edits made elsewhere.
                for await _ in env.diary.observeEntries(on: Date()) {
                    weeks = env.recentWeeklyStats(count: 5, endingWith: Date())
                }
            }
            .sheet(item: $weightModel) { model in
                WeightEntryView(model: model) { toast = "weight.saved" }
            }
            .kToast($toast)
        }
    }

    // MARK: Pieces

    /// F30: the current week in four figures.
    @ViewBuilder private var weekStats: some View {
        if let week = weeks.last {
            KCard(tone: .light) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("progress.week")
                        .font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
                    if week.loggedDays.isEmpty {
                        Text("progress.nodata").font(KFont.bodySm).foregroundStyle(KColor.textSecondary)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 14) {
                            figure("progress.average", Text("value.kcal \(Text(week.averageNet ?? 0, format: .number.precision(.fractionLength(0))))"))
                            figure("progress.total", Text("budget.total \(Text(week.totalNet, format: .number.precision(.fractionLength(0)))) \(Text(week.budget, format: .number.precision(.fractionLength(0))))"))
                            figure("progress.gap", Text("value.kcal \(Text(week.cumulativeGap, format: .number.sign(strategy: .always()).precision(.fractionLength(0))))"))
                            figure("progress.protein", Text("value.g \(Text(week.averageProtein ?? 0, format: .number.precision(.fractionLength(0))))"))
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func figure(_ label: LocalizedStringKey, _ value: Text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(KFont.micro).foregroundStyle(KColor.textSecondary)
            value.font(KFont.tileValue).foregroundStyle(KColor.textPrimary).minimumScaleFactor(0.7).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    /// The latest three badges, with a way into the full list.
    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("badges.title")
                    .font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
                Spacer()
                NavigationLink("badges.see_all") { BadgesScreen() }
                    .font(KFont.action).foregroundStyle(KColor.azure600)
            }
            if badges.isEmpty {
                KCard(tone: .muted) {
                    Text("badges.none").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
            } else {
                HStack(spacing: KSpace.tileGap) {
                    ForEach(recentTypes, id: \.self) { type in
                        VStack(spacing: 6) {
                            Image(systemName: type.symbol)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(type.tint)
                                .frame(width: 40, height: 40)
                                .background(type.tintBackground, in: .kRounded(KRadius.md))
                                .accessibilityHidden(true)
                            Text(type.title).font(KFont.micro).foregroundStyle(KColor.textPrimary)
                                .multilineTextAlignment(.center).lineLimit(2)
                        }
                        .padding(.vertical, 12).padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .background(KColor.card, in: .kRounded(KRadius.xl))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    /// Up to three distinct types, most recently earned first.
    private var recentTypes: [BadgeType] {
        var seen: [BadgeType] = []
        for badge in badges where !seen.contains(badge.type) { seen.append(badge.type) }
        return Array(seen.prefix(3))
    }

    @ViewBuilder private var weeksChart: some View {
        if weeks.contains(where: { !$0.loggedDays.isEmpty }), let goal = env.profile?.dailyCalorieGoal {
            KCard(tone: .light) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("progress.bars.title").font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                    Text("progress.bars.subtitle").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                    WeeklyBarsChart(weeks: weeks, goal: goal).padding(.top, 8)
                }
            }
        }
    }

    private func hero(_ profile: UserProfile) -> some View {
        let change = profile.currentWeight - profile.startWeight
        return KCard(tone: .dark, radius: KRadius.xxxl, padding: EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18)) {
            VStack(alignment: .leading, spacing: 10) {
                Text("progress.weight").font(KFont.bodySm).foregroundStyle(KColor.onDarkMuted)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(profile.currentWeight, format: .number.precision(.fractionLength(1)))
                        .font(KFont.stat).foregroundStyle(.white)
                    Text("unit.kg").font(KFont.title).foregroundStyle(.white.opacity(0.55))
                }
                Text("progress.delta \(Text(change, format: .number.sign(strategy: .always()).precision(.fractionLength(1))))")
                    .font(KFont.captionBold).foregroundStyle(KColor.azure400)
                WeightChart(entries: inRange, target: profile.targetWeight)
                HStack {
                    if let first = inRange.min(by: { $0.date < $1.date }) {
                        Text(first.date, format: .dateTime.day().month(.abbreviated))
                    }
                    Spacer()
                    Text("progress.target \(Text(profile.targetWeight, format: .number.precision(.fractionLength(1))))")
                    Spacer()
                    Text("progress.today")
                }
                .font(KFont.micro).foregroundStyle(KColor.onDarkSubtle)
            }
        }
    }
}

extension WeightFormModel: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

#Preview { ProgressScreen().environment(AppEnvironment.preview()) }
