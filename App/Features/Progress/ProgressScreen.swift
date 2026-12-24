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
            .task {
                for await result in env.weights.observeAll() { weighings = result }
            }
            .sheet(item: $weightModel) { model in
                WeightEntryView(model: model) { toast = "weight.saved" }
            }
            .kToast($toast)
        }
    }

    // MARK: Pieces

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
