import Domain
import SwiftUI

/// Quick weighing (design 2n).
struct WeightEntryView: View {
    var onSaved: () -> Void = {}

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model: WeightFormModel
    @State private var weighings: [WeightEntry] = []

    init(model: WeightFormModel, onSaved: @escaping () -> Void = {}) {
        _model = State(initialValue: model)
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    DatePicker("weight.date", selection: $model.date, in: ...Date(), displayedComponents: .date)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    value
                    steps
                    KCard(tone: .dark, radius: KRadius.xxxl) {
                        WeightChart(entries: weighings, target: env.profile?.targetWeight)
                    }
                    if !weighings.isEmpty { lastWeighings }
                    if let error = model.error {
                        Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                    }
                    Button("weight.save") {
                        guard model.save(using: env.weights) else { return }
                        try? env.syncCurrentWeight()
                        onSaved()
                        dismiss()
                    }
                    .buttonStyle(.k(.primary))
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.vertical, 16)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("weight.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink("weight.history") { WeightHistoryView() }
                }
            }
            .task {
                for await result in env.weights.observeAll() { weighings = result }
            }
        }
    }

    // MARK: Pieces

    private var value: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(model.weight, format: .number.precision(.fractionLength(1)))
                    .font(.custom(KFont.family, size: 60, relativeTo: .largeTitle).weight(.heavy))
                    .tracking(-2.5)
                    .foregroundStyle(KColor.textPrimary)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("unit.kg").font(KFont.h2).foregroundStyle(KColor.textTertiary)
            }
            if let delta = model.delta, delta != 0 {
                Text("weight.delta \(Text(delta, format: .number.sign(strategy: .always()).precision(.fractionLength(1))))")
                    .font(KFont.bodySm).foregroundStyle(KColor.azure600)
            }
        }
        .accessibilityElement(children: .combine)
        .animation(.snappy, value: model.weight)
    }

    private var steps: some View {
        HStack(spacing: 8) {
            ForEach(WeightFormModel.steps, id: \.self) { step in
                Button { model.adjust(by: step) } label: {
                    Text(step, format: .number.sign(strategy: .always()).precision(.fractionLength(1)))
                        .font(KFont.title).foregroundStyle(KColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: KSpace.minTouchTarget + 6)
                        .background(KColor.card, in: .kRounded(KRadius.lg))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var lastWeighings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("weight.last")
                .font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
            KListCard {
                ForEach(weighings.prefix(4)) { entry in
                    WeighingRow(entry: entry)
                }
            }
        }
    }
}

/// One line of a weighing list: date and weight.
struct WeighingRow: View {
    let entry: WeightEntry

    var body: some View {
        KListRow(
            title: Text(entry.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).year()),
            detail: entry.source == nil ? nil : Text("health.badge")
        ) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(entry.weight, format: .number.precision(.fractionLength(1)))
                    .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                Text("unit.kg").font(KFont.caption).foregroundStyle(KColor.textTertiary)
            }
        }
    }
}

#Preview { WeightEntryView(model: WeightFormModel(initial: 81.4, previous: 81.8)).environment(AppEnvironment.preview()) }
