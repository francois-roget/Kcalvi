import Domain
import SwiftUI

/// What opens the add flow: the meal to fill and, optionally, a filter to start on.
struct AddRequest: Identifiable {
    let id = UUID()
    var meal: MealType
    var filter: AddEntryView.Filter = .all
}

struct AddEntryView: View {
    enum Filter { case all, recents, favorites, foods, recipes }

    let date: Date
    /// Receives the toast to show once something was added.
    var onAdded: (LocalizedStringKey) -> Void = { _ in }
    @State private var meal: MealType
    @State private var filter: Filter

    init(
        date: Date, meal: MealType, filter: Filter = .all,
        onAdded: @escaping (LocalizedStringKey) -> Void = { _ in }
    ) {
        self.date = date
        self.onAdded = onAdded
        _meal = State(initialValue: meal)
        _filter = State(initialValue: filter)
    }

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var foods: [Food] = []
    @State private var recipes: [Recipe] = []
    @State private var recipeServing: [UUID: NutritionValues] = [:]
    @State private var quantity: QuantityModel?
    @State private var saveError: DomainError?
    /// F07: position of each used food/recipe in the history, 0 being the most recent.
    @State private var recentRank: [UUID: Int] = [:]
    /// The same meal on the day before `date`, offered as a one-tap copy (F15).
    @State private var previousDayMeal: [DiaryEntry] = []
    @State private var creatingFood = false
    @State private var reference = ReferenceSearchModel()

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private var shownFoods: [Food] {
        switch filter {
        case .all, .foods: foods
        case .recents: foods.filter { recentRank[$0.id] != nil }.sorted { recentRank[$0.id, default: 0] < recentRank[$1.id, default: 0] }
        case .favorites: foods.filter(\.isFavorite)
        case .recipes: []
        }
    }

    private var shownRecipes: [Recipe] {
        switch filter {
        case .all, .recipes: recipes
        case .recents: recipes.filter { recentRank[$0.id] != nil }.sorted { recentRank[$0.id, default: 0] < recentRank[$1.id, default: 0] }
        case .favorites: recipes.filter(\.isFavorite)
        case .foods: []
        }
    }

    /// The Ciqual block only answers a typed search over foods.
    private var showsReference: Bool {
        !trimmedQuery.isEmpty && (filter == .all || filter == .foods) && !reference.results.isEmpty
    }

    /// A search that found no food offers to create it (a recipe-only filter does not).
    private var canCreateFromQuery: Bool {
        !trimmedQuery.isEmpty && shownFoods.isEmpty && filter != .recipes
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    mealPicker
                    filters
                    if showsCopyBox { copyBox }
                    if shownFoods.isEmpty && shownRecipes.isEmpty && !showsReference {
                        if filter == .recents && trimmedQuery.isEmpty {
                            KEmptyState(symbol: "clock.arrow.circlepath", title: "add.recents.title", message: "add.recents.message")
                        } else {
                            KEmptyState(symbol: "magnifyingglass", title: "library.noresult.title", message: "add.noresult.message")
                        }
                    }
                    if !shownRecipes.isEmpty {
                        KListCard {
                            ForEach(shownRecipes) { recipe in
                                Button { pick(recipe) } label: { row(Text(verbatim: recipe.name), recipeDetail(recipe)) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    if !shownFoods.isEmpty {
                        KListCard {
                            ForEach(shownFoods) { food in
                                Button { quantity = QuantityModel(subject: .food(food)) } label: {
                                    row(Text(verbatim: food.name), foodDetail(food))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if showsReference {
                        ReferenceResultsSection(model: reference, onPick: pick)
                    }
                    if canCreateFromQuery {
                        Button("add.create \(trimmedQuery)") { creatingFood = true }
                            .buttonStyle(.k(showsReference ? .secondary : .primary))
                    }
                    if let saveError {
                        Text(saveError.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                    }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("add.title")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "library.search")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
            }
            .task(id: query) {
                for await result in env.foods.observeSearch(query) { foods = result }
            }
            .task(id: query) {
                for await result in env.recipes.observeSearch(query) {
                    recipes = result
                    loadServings(for: result)
                }
            }
            .task(id: reference.key(for: query)) {
                let key = reference.key(for: query)
                await reference.run(key, repository: env.reference, foods: env.foods)
                guard filter == .all || filter == .foods else { return }
                await reference.recordIfStillEmpty(
                    key, alsoEmpty: { shownFoods.isEmpty && recipes.isEmpty }, log: env.searchLog
                )
            }
            .onChange(of: query) { reference.resetLimit() }
            .task(id: meal) { loadHistory() }
            .sheet(isPresented: $creatingFood) {
                FoodFormView(initialName: trimmedQuery) { food in
                    quantity = QuantityModel(subject: .food(food))
                }
            }
            .sheet(item: $quantity) { model in
                QuantitySheet(model: model, mealTitle: meal.title) { add(model) }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: Pieces

    private var mealPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(MealType.allCases, id: \.self) { type in
                    KChip(title: type.title, isSelected: meal == type) { meal = type }
                }
            }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                KChip(title: "library.filter.all", isSelected: filter == .all) { filter = .all }
                KChip(title: "library.filter.recents", isSelected: filter == .recents) { filter = .recents }
                KChip(title: "library.filter.favorites", isSelected: filter == .favorites) { filter = .favorites }
                KChip(title: "library.filter.foods", isSelected: filter == .foods) { filter = .foods }
                KChip(title: "library.filter.recipes", isSelected: filter == .recipes) { filter = .recipes }
            }
        }
    }

    private var showsCopyBox: Bool {
        trimmedQuery.isEmpty && !previousDayMeal.isEmpty && (filter == .all || filter == .recents)
    }

    private var copyBox: some View {
        Button(action: copyPreviousDay) {
            KCard(tone: .accent) {
                HStack(spacing: 12) {
                    Image(systemName: "doc.on.doc.fill")
                        .foregroundStyle(KColor.azure600)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("add.copy.title").font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                        Text("add.copy.detail \(Text(meal.title)) \(Text(calculateConsumedCalories(previousDayMeal), format: .number.precision(.fractionLength(0))))")
                            .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                    }
                    Spacer()
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func row(_ title: Text, _ detail: Text) -> some View {
        KListRow(title: title, detail: detail) {
            Image(systemName: "plus.circle.fill")
                .font(.title3)
                .foregroundStyle(KColor.azure600)
                .accessibilityHidden(true)
        }
    }

    private func foodDetail(_ food: Food) -> Text {
        Text("library.food.detail \(Text(food.referenceQuantity, format: .number)) \(food.referenceUnit) \(Text(food.nutrition.calories, format: .number.precision(.fractionLength(0))))")
    }

    private func recipeDetail(_ recipe: Recipe) -> Text {
        Text("add.recipe.detail \(Text(recipeServing[recipe.id]?.calories ?? 0, format: .number.precision(.fractionLength(0))))")
    }

    // MARK: Actions

    private func loadHistory() {
        let sources = (try? env.diary.recentSources(limit: 40)) ?? []
        var ranks: [UUID: Int] = [:]
        for (index, source) in sources.enumerated() {
            switch source {
            case .food(let id, _), .recipe(let id): ranks[id] = index
            }
        }
        recentRank = ranks
        let before = env.dayBefore(date)
        previousDayMeal = ((try? env.diary.entries(on: before)) ?? []).filter { $0.mealType == meal }
    }

    private func copyPreviousDay() {
        do throws(DomainError) {
            try env.copyEntries(from: env.dayBefore(date), meal: meal, to: date)
            onAdded("journal.copied")
            dismiss()
        } catch {
            saveError = error
        }
    }

    private func loadServings(for recipes: [Recipe]) {
        let calories = (try? env.recipes.caloriesPerPortion(for: recipes)) ?? [:]
        for recipe in recipes {
            recipeServing[recipe.id] = NutritionValues(calories: calories[recipe.id] ?? 0, protein: 0, carbs: 0, fat: 0)
        }
    }

    /// Resolves the full per-serving nutrition of a recipe before opening the sheet.
    private func pick(_ recipe: Recipe) {
        do throws(DomainError) {
            let draft = try RecipeFormModel(editing: recipe, recipes: env.recipes, foods: env.foods)
            quantity = QuantityModel(subject: .recipe(recipe, perServing: draft.perServing))
        } catch {
            saveError = error
        }
    }

    /// Opens the quantity sheet on a Ciqual food: the library copy if there is one, else a fresh
    /// copy that is only stored when the entry is added.
    private func pick(_ food: ReferenceFood) {
        do throws(DomainError) {
            if let existing = try env.foods.findBySource(food.librarySource) {
                quantity = QuantityModel(subject: .food(existing))
            } else {
                quantity = QuantityModel(subject: .food(food.makeFood()), reference: ReferenceNote(food))
            }
        } catch {
            saveError = error
        }
    }

    private func add(_ model: QuantityModel) {
        guard let entry = model.makeEntry(date: date, meal: meal) else { return }
        do throws(DomainError) {
            if model.reference != nil, case .food(var copy) = model.subject {
                copy.isFavorite = model.addToFavorites
                try env.addToLibrary(copy)
            }
            _ = try env.diary.create(entry)
            updateFavorite(model)
            quantity = nil
            onAdded("journal.added")
            dismiss()
        } catch {
            saveError = error
        }
    }

    private func updateFavorite(_ model: QuantityModel) {
        guard model.reference == nil else { return }  // a new copy was stored with its favorite flag
        switch model.subject {
        case .food(var food) where food.isFavorite != model.addToFavorites:
            food.isFavorite = model.addToFavorites
            _ = try? env.foods.update(food)
        case .recipe(var recipe, _) where recipe.isFavorite != model.addToFavorites:
            recipe.isFavorite = model.addToFavorites
            _ = try? env.recipes.update(recipe, ingredients: nil)
        default:
            break
        }
    }
}

extension QuantityModel: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}
