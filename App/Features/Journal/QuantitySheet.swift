import Domain
import SwiftUI

struct QuantitySheet: View {
    @Bindable var model: QuantityModel
    let mealTitle: LocalizedStringKey
    let onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: model.name).font(KFont.h2).foregroundStyle(KColor.textPrimary)
                    Text("quantity.unit \(model.unit)").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
                Spacer()
                Text("recipe.total.value \(Text(model.nutrition.calories, format: .number.precision(.fractionLength(0))))")
                    .font(KFont.h1)
                    .foregroundStyle(KColor.azure600)
                    .contentTransition(.numericText())
            }
            if let note = model.reference { ReferenceNoticeView(note: note) }
            KField(label: "ingredient.quantity", unit: LocalizedStringKey(model.unit)) {
                TextField("", value: $model.quantity, format: .number)
                    .keyboardType(.decimalPad)
                    .onChange(of: model.quantity) { model.quantityEdited() }
            }
            if !model.portions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(model.portions) { portion in
                            KChip(title: LocalizedStringKey(portion.label), isSelected: model.selectedPortion?.id == portion.id) {
                                model.select(portion)
                            }
                        }
                    }
                }
            }
            MacroSummary(nutrition: model.nutrition)
            Toggle("quantity.favorite", isOn: $model.addToFavorites)
                .font(KFont.body)
                .tint(KColor.azure600)
            Spacer(minLength: 0)
            Button("quantity.add \(Text(mealTitle))", action: onAdd)
                .buttonStyle(.k(.primary))
                .disabled(!model.isValid)
        }
        .padding(KSpace.screenH)
        .padding(.top, 8)
        .background(KColor.sand100.ignoresSafeArea())
    }
}
