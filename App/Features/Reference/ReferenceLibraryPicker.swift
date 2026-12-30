import Domain
import SwiftUI

/// Library entry point (Sprint 9): search the Ciqual table and copy foods into "Mes aliments"
/// without logging a meal.
struct ReferenceLibraryPicker: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var model = ReferenceSearchModel()
    @State private var chosen: ReferenceFood?

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    if trimmedQuery.isEmpty {
                        KEmptyState(symbol: "magnifyingglass", title: "reference.picker.hint.title", message: "reference.picker.hint.message")
                    } else if model.results.isEmpty {
                        if let failure = model.failure {
                            Text(failure.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                        } else {
                            KEmptyState(symbol: "magnifyingglass", title: "library.noresult.title", message: "reference.picker.noresult.message")
                        }
                    } else {
                        ReferenceResultsSection(model: model) { chosen = $0 }
                    }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("reference.picker.title")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "library.search")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.close") { dismiss() } }
            }
            .task(id: model.key(for: query)) {
                let key = model.key(for: query)
                await model.run(key, repository: env.reference, foods: env.foods)
                await model.recordIfStillEmpty(key, alsoEmpty: { true }, log: env.searchLog)
            }
            .onChange(of: query) { model.resetLimit() }
            .sheet(item: $chosen) { food in
                ReferenceFoodSheet(food: food, alreadyInLibrary: model.inLibrary.contains(food.librarySource)) {
                    model.refreshLibrary(foods: env.foods)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }
}

/// Values per 100 g of a Ciqual food, with the copy button of the library picker.
struct ReferenceFoodSheet: View {
    let food: ReferenceFood
    let alreadyInLibrary: Bool
    let onAdded: () -> Void

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var failure: DomainError?

    private var copy: Food { food.makeFood() }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: food.name).font(KFont.h2).foregroundStyle(KColor.textPrimary)
                    if let group = food.groupName {
                        Text(verbatim: group).font(KFont.caption).foregroundStyle(KColor.textSecondary)
                    }
                    Text("reference.per100").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
                Spacer()
                Text("recipe.total.value \(Text(copy.nutrition.calories, format: .number.precision(.fractionLength(0))))")
                    .font(KFont.h1)
                    .foregroundStyle(KColor.azure600)
            }
            ReferenceNoticeView(note: ReferenceNote(food))
            MacroSummary(nutrition: copy.nutrition)
            if let failure {
                Text(failure.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
            }
            Spacer(minLength: 0)
            if alreadyInLibrary {
                Label("reference.inlibrary", systemImage: "checkmark.circle.fill")
                    .font(KFont.title).foregroundStyle(KColor.olive500)
                    .frame(maxWidth: .infinity, minHeight: 50)
            } else {
                Button("reference.add", action: add).buttonStyle(.k(.primary))
            }
        }
        .padding(KSpace.screenH)
        .padding(.top, 8)
        .background(KColor.sand100.ignoresSafeArea())
    }

    private func add() {
        do throws(DomainError) {
            try env.addToLibrary(copy)
            onAdded()
            dismiss()
        } catch {
            failure = error
        }
    }
}
