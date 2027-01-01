import Domain
import SwiftUI

/// F26: every weighing, newest first. Tap a line to delete it.
struct WeightHistoryView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var weighings: [WeightEntry] = []
    @State private var toDelete: WeightEntry?
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.blockGap) {
                if let profile = env.profile { summary(profile) }
                if weighings.isEmpty {
                    KEmptyState(symbol: "scalemass", title: "weight.empty.title", message: "weight.empty.message")
                } else {
                    KListCard {
                        ForEach(weighings) { entry in
                            // A weighing read from Apple Santé is not deleted here: it would come back at the next full read.
                            Button { if entry.source == nil { toDelete = entry } } label: { WeighingRow(entry: entry) }
                                .buttonStyle(.plain)
                        }
                    }
                    Text("weight.history.footnote")
                        .font(.custom(KFont.family, size: 11.5, relativeTo: .caption2).weight(.medium))
                        .foregroundStyle(KColor.textQuaternary)
                        .frame(maxWidth: .infinity)
                }
                if let errorText {
                    Text(errorText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                }
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle("weight.history")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            for await result in env.weights.observeAll() { weighings = result }
        }
        .confirmationDialog(
            Text(verbatim: ""), isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
            titleVisibility: .hidden, presenting: toDelete
        ) { entry in
            Button("journal.delete", role: .destructive) { delete(entry) }
            Button("action.cancel", role: .cancel) {}
        }
    }

    /// F26: start, current, change since the start.
    private func summary(_ profile: UserProfile) -> some View {
        let change = profile.currentWeight - profile.startWeight
        return KCard(tone: .dark, radius: KRadius.xxxl) {
            HStack {
                figure("weight.start", profile.startWeight)
                Spacer()
                figure("weight.current", profile.currentWeight)
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("weight.change").font(KFont.micro).foregroundStyle(KColor.onDarkSubtle)
                    Text(change, format: .number.sign(strategy: .always()).precision(.fractionLength(1)))
                        .font(KFont.tileValue).foregroundStyle(KColor.azure400)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func figure(_ label: LocalizedStringKey, _ kilos: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(KFont.micro).foregroundStyle(KColor.onDarkSubtle)
            Text(kilos, format: .number.precision(.fractionLength(1)))
                .font(KFont.tileValue).foregroundStyle(.white)
        }
    }

    private func delete(_ entry: WeightEntry) {
        do throws(DomainError) {
            try env.weights.delete(entry.id)
            try env.syncCurrentWeight()
            errorText = nil
        } catch {
            errorText = error.localizedText
        }
    }
}

#Preview { NavigationStack { WeightHistoryView() }.environment(AppEnvironment.preview()) }
