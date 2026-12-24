import Domain
import SwiftUI

/// Two steps in one stable-height sheet: pick a food, then a quantity
/// (reference unit or usual portions).
struct IngredientPickerView: View {
    enum Mode { case reference, portions }

    let onPick: (Food, Double, UUID?) -> Void

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var foods: [Food] = []
    @State private var selected: Food?
    @State private var mode: Mode = .reference
    @State private var quantity: Double?
    @State private var portionID: UUID?
    @State private var count: Double? = 1

    var body: some View {
        NavigationStack {
            Group {
                if let food = selected { quantityStep(food) } else { listStep }
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("ingredient.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
            }
        }
        .presentationDetents([.fraction(0.7)])
        .presentationDragIndicator(.visible)
    }

    private var listStep: some View {
        ScrollView {
            VStack(spacing: 12) {
                if foods.isEmpty {
                    KEmptyState(symbol: "magnifyingglass", title: "library.noresult.title", message: "ingredient.empty")
                } else {
                    KListCard {
                        ForEach(foods) { food in
                            Button { select(food) } label: {
                                KListRow(title: Text(verbatim: food.name), detail: Text("library.food.detail \(Text(food.referenceQuantity, format: .number)) \(food.referenceUnit) \(Text(food.nutrition.calories, format: .number.precision(.fractionLength(0))))")) {
                                    Image(systemName: "chevron.right").foregroundStyle(KColor.textQuaternary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 12)
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "library.search.foods")
        .task(id: query) {
            for await result in env.foods.observeSearch(query) { foods = result }
        }
    }

    private func quantityStep(_ food: Food) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: food.name).font(KFont.h2).foregroundStyle(KColor.textPrimary)
            if !food.portions.isEmpty {
                HStack(spacing: 7) {
                    KChip(title: "ingredient.mode.reference", isSelected: mode == .reference) { mode = .reference }
                    KChip(title: "ingredient.mode.portions", isSelected: mode == .portions) { mode = .portions }
                }
            }
            if mode == .reference || food.portions.isEmpty {
                KField(label: "ingredient.quantity", unit: LocalizedStringKey(food.referenceUnit)) {
                    TextField("", value: $quantity, format: .number).keyboardType(.decimalPad)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(food.portions.sorted { $0.position < $1.position }) { portion in
                            KChip(title: LocalizedStringKey(portion.label), isSelected: portionID == portion.id) {
                                portionID = portion.id
                            }
                        }
                    }
                }
                KField(label: "ingredient.count") {
                    TextField("", value: $count, format: .number).keyboardType(.decimalPad)
                }
            }
            Spacer()
            HStack(spacing: 10) {
                Button("action.back") { selected = nil }.buttonStyle(.k(.secondary))
                Button("ingredient.add") { confirm(food) }
                    .buttonStyle(.k(.primary))
                    .disabled(resolvedQuantity(food) == nil)
            }
        }
        .padding(KSpace.screenH)
    }

    private func select(_ food: Food) {
        selected = food
        mode = .reference
        quantity = food.referenceQuantity
        portionID = food.portions.sorted { $0.position < $1.position }.first?.id
        count = 1
    }

    private func resolvedQuantity(_ food: Food) -> Double? {
        if mode == .reference || food.portions.isEmpty {
            guard let quantity, quantity > 0 else { return nil }
            return quantity
        }
        guard let portion = food.portions.first(where: { $0.id == portionID }), let count, count > 0 else { return nil }
        return convertPortionToReferenceQuantity(portion: portion, count: count)
    }

    private func confirm(_ food: Food) {
        guard let value = resolvedQuantity(food) else { return }
        let usesPortion = mode == .portions && !food.portions.isEmpty
        onPick(food, value, usesPortion ? portionID : nil)
        dismiss()
    }
}
