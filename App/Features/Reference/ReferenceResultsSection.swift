import Domain
import SwiftUI

/// The "Base Ciqual" block shared by the add-to-meal search and the library picker.
struct ReferenceResultsSection: View {
    let model: ReferenceSearchModel
    let onPick: (ReferenceFood) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("reference.section.title")
                    .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                    .foregroundStyle(KColor.textSecondary)
                Text("reference.section.subtitle")
                    .font(KFont.caption)
                    .foregroundStyle(KColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            KListCard {
                ForEach(model.results) { food in
                    Button { onPick(food) } label: {
                        KListRow(title: Text(verbatim: food.name), detail: detail(food)) {
                            if model.inLibrary.contains(food.librarySource) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(KColor.olive500)
                                    .accessibilityLabel("reference.inlibrary")
                            } else {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(KColor.azure600)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            if model.hasMore {
                Button("reference.more") { model.showMore() }
                    .buttonStyle(.k(.ghost))
                    .frame(minHeight: KSpace.minTouchTarget)
            }
            if let failure = model.failure {
                Text(failure.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
            }
        }
    }

    private func detail(_ food: ReferenceFood) -> Text {
        Text("library.food.detail \(Text(100, format: .number)) \("g") \(Text(food.value(.energyKcal).amount ?? 0, format: .number.precision(.fractionLength(0))))")
    }
}

/// Nutrition notices of a reference food that is about to be copied: the source, and the cases
/// where a value was recomputed or is missing.
struct ReferenceNoticeView: View {
    let note: ReferenceNote

    var body: some View {
        VStack(spacing: 8) {
            KCard(tone: .info, radius: KRadius.lg) {
                Label("reference.source.note", systemImage: "info.circle")
                    .font(KFont.caption).foregroundStyle(KColor.textPrimary)
            }
            if note.hasCalculatedEnergy {
                KCard(tone: .warm, radius: KRadius.lg) {
                    Label("reference.calculated.note", systemImage: "function")
                        .font(KFont.caption).foregroundStyle(KColor.textPrimary)
                }
            }
            if note.hasMissingValues {
                KCard(tone: .warm, radius: KRadius.lg) {
                    Label("reference.missing.note", systemImage: "questionmark.circle")
                        .font(KFont.caption).foregroundStyle(KColor.textPrimary)
                }
            }
        }
    }
}

struct ReferenceNote: Equatable {
    var hasCalculatedEnergy: Bool
    var hasMissingValues: Bool

    init(_ food: ReferenceFood) {
        hasCalculatedEnergy = food.hasCalculatedEnergy
        hasMissingValues = !food.missingCoreValues.isEmpty
    }
}
