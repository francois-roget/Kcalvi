import Domain
import SwiftUI

struct LibraryView: View {
    enum Filter { case all, favorites, foods, recipes }

    enum Sheet: Identifiable {
        case newFood
        case newRecipe
        case reference
        case editFood(Food)

        var id: String {
            switch self {
            case .newFood: "new"
            case .newRecipe: "new-recipe"
            case .reference: "reference"
            case .editFood(let food): food.id.uuidString
            }
        }
    }

    @Environment(AppEnvironment.self) private var env
    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var foods: [Food] = []
    @State private var recipes: [Recipe] = []
    @State private var recipeCalories: [UUID: Double] = [:]
    @State private var sheet: Sheet?

    private var shownFoods: [Food] {
        switch filter {
        case .all, .foods: foods
        case .favorites: foods.filter(\.isFavorite)
        case .recipes: []
        }
    }

    private var shownRecipes: [Recipe] {
        switch filter {
        case .all, .recipes: recipes
        case .favorites: recipes.filter(\.isFavorite)
        case .foods: []
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    filters
                    countsHero
                    if shownFoods.isEmpty && shownRecipes.isEmpty {
                        empty
                    }
                    if !shownRecipes.isEmpty { section("library.recipes") { recipeList } }
                    if !shownFoods.isEmpty { section("library.foods") { foodList } }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("tab.library")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "library.search")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("library.new.food", systemImage: "fork.knife") { sheet = .newFood }
                        Button("library.new.recipe", systemImage: "list.bullet.rectangle") { sheet = .newRecipe }
                        Button("library.new.reference", systemImage: "magnifyingglass") { sheet = .reference }
                    } label: {
                        Label("action.add", systemImage: "plus").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(KColor.ink800)
                }
            }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .newFood: FoodFormView()
                case .newRecipe: RecipeFormView()
                case .reference: ReferenceLibraryPicker()
                case .editFood(let food): FoodFormView(editing: food)
                }
            }
            .task(id: query) {
                for await result in env.foods.observeSearch(query) { foods = result }
            }
            .task(id: query) {
                for await result in env.recipes.observeSearch(query) {
                    recipes = result
                    recipeCalories = (try? env.recipes.caloriesPerPortion(for: result)) ?? [:]
                }
            }
        }
    }

    // MARK: Pieces

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                KChip(title: "library.filter.all", isSelected: filter == .all) { filter = .all }
                KChip(title: "library.filter.favorites", isSelected: filter == .favorites) { filter = .favorites }
                KChip(title: "library.filter.foods", isSelected: filter == .foods) { filter = .foods }
                KChip(title: "library.filter.recipes", isSelected: filter == .recipes) { filter = .recipes }
            }
        }
    }

    private var countsHero: some View {
        let favorites = foods.filter(\.isFavorite).count + recipes.filter(\.isFavorite).count
        return KCard(tone: .dark, radius: KRadius.xxxl, padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)) {
            HStack(spacing: 0) {
                count(foods.count, "library.count.foods", .white)
                Rectangle().fill(KColor.ink700).frame(width: 1, height: 40)
                count(recipes.count, "library.count.recipes", KColor.terracotta300)
                Rectangle().fill(KColor.ink700).frame(width: 1, height: 40)
                count(favorites, "library.count.favorites", KColor.azure400)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func count(_ value: Int, _ label: LocalizedStringKey, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number).font(KFont.stat).foregroundStyle(color)
            Text(label).font(KFont.micro).foregroundStyle(KColor.onDarkMuted)
        }
        .frame(maxWidth: .infinity)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(KColor.textSecondary)
            content()
        }
    }

    private var foodList: some View {
        KListCard {
            ForEach(shownFoods) { food in
                Button { sheet = .editFood(food) } label: {
                    KListRow(title: Text(verbatim: food.name), detail: foodDetail(food)) {
                        favoriteButton(isOn: food.isFavorite) { toggleFavorite(food) }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var recipeList: some View {
        KListCard {
            ForEach(shownRecipes) { recipe in
                NavigationLink(value: recipe) {
                    KListRow(title: Text(verbatim: recipe.name), detail: recipeDetail(recipe)) {
                        favoriteButton(isOn: recipe.isFavorite) { toggleFavorite(recipe) }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func foodDetail(_ food: Food) -> Text {
        Text("library.food.detail \(Text(food.referenceQuantity, format: .number)) \(food.referenceUnit) \(Text(food.nutrition.calories, format: .number.precision(.fractionLength(0))))")
    }

    private func recipeDetail(_ recipe: Recipe) -> Text {
        Text("library.recipe.detail \(Text(recipe.servings, format: .number)) \(Text(recipeCalories[recipe.id] ?? 0, format: .number.precision(.fractionLength(0))))")
    }

    private func favoriteButton(isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(isOn ? "action.unfavorite" : "action.favorite", systemImage: isOn ? "star.fill" : "star", action: action)
            .labelStyle(.iconOnly)
            .foregroundStyle(isOn ? KColor.terracotta600 : KColor.textTertiary)
            .frame(minWidth: KSpace.minTouchTarget, minHeight: KSpace.minTouchTarget)
    }

    @ViewBuilder private var empty: some View {
        if query.isEmpty && foods.isEmpty && recipes.isEmpty {
            VStack(spacing: 12) {
                KEmptyState(symbol: "books.vertical", title: "library.empty.title", message: "library.empty.message")
                Button("library.empty.action") { sheet = .newFood }.buttonStyle(.k(.primary))
            }
        } else {
            KEmptyState(symbol: "magnifyingglass", title: "library.noresult.title", message: "library.noresult.message")
        }
    }

    // MARK: Actions

    private func toggleFavorite(_ food: Food) {
        var updated = food
        updated.isFavorite.toggle()
        _ = try? env.foods.update(updated)
    }

    private func toggleFavorite(_ recipe: Recipe) {
        var updated = recipe
        updated.isFavorite.toggle()
        _ = try? env.recipes.update(updated, ingredients: nil)
    }
}

#Preview { LibraryView().environment(AppEnvironment.preview()) }
