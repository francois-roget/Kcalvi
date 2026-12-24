import Domain
import SwiftUI

/// Edit what was eaten (F14): quantity and meal of an existing diary entry.
struct EntryEditSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model: EntryEditModel
    let onSaved: () -> Void

    init(entry: DiaryEntry, onSaved: @escaping () -> Void = {}) {
        _model = State(initialValue: EntryEditModel(entry: entry))
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: model.entry.label).font(KFont.h2).foregroundStyle(KColor.textPrimary)
                        Text("quantity.unit \(model.entry.unit)").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                    }
                    Spacer()
                    Text("recipe.total.value \(Text(model.nutrition.calories, format: .number.precision(.fractionLength(0))))")
                        .font(KFont.h1).foregroundStyle(KColor.azure600)
                        .contentTransition(.numericText())
                }
                KField(label: "ingredient.quantity", unit: LocalizedStringKey(model.entry.unit)) {
                    TextField("", value: $model.quantity, format: .number).keyboardType(.decimalPad)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(MealType.allCases, id: \.self) { type in
                            KChip(title: type.title, isSelected: model.meal == type) { model.meal = type }
                        }
                    }
                }
                if let error = model.error {
                    Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                }
                Spacer(minLength: 0)
                Button("action.save") {
                    guard model.save(using: env.diary) else { return }
                    onSaved()
                    dismiss()
                }
                .buttonStyle(.k(.primary))
                .disabled(!model.hasChanges)
            }
            .padding(KSpace.screenH)
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("journal.edit.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}
