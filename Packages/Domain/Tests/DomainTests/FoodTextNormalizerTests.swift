import Testing
@testable import Domain

struct FoodTextNormalizerTests {
    @Test(arguments: [
        ("Crème fraîche", "creme fraiche"),
        ("CRÈME", "creme"),
        ("Œuf dur", "oeuf dur"),
        ("œufs", "oeuf"),
        ("Maïs doux", "mais doux"),
        ("Poulet, blanc, cuit", "poulet blanc cuit"),
        ("  pain   complet  ", "pain complet"),
        ("Pain complet (à la farine T150)", "pain complet farine t150"),
    ])
    func `Case, diacritics and punctuation are folded`(input: String, expected: String) {
        #expect(FoodTextNormalizer.normalize(input) == expected)
    }

    @Test func `Culinary stop words are dropped`() {
        #expect(FoodTextNormalizer.normalize("blanc de poulet") == "blanc poulet")
        #expect(FoodTextNormalizer.normalize("huile d'olive") == "huile olive")
        #expect(FoodTextNormalizer.normalize("Steak haché au four et aux oignons") == "steak hache four oignon")
    }

    @Test func `sans is kept because it separates two Ciqual foods`() {
        #expect(FoodTextNormalizer.normalize("cuit, sans sel ajouté") == "cuit sans sel ajoute")
    }

    @Test(arguments: [
        ("tomates", "tomate"),
        ("haricots verts", "haricot vert"),
        ("choux", "chou"),
        // Too short to be a plural: left alone.
        ("riz", "riz"),
        // Not plurals: kept whole.
        ("pois", "pois"),
        ("gras", "gras"),
        ("mais", "mais"),
        ("sans", "sans"),
        ("doux", "doux"),
        ("noix de coco", "noix coco"),
        ("oeuf", "oeuf"),
        ("grass", "grass"),
    ])
    func `Simple French plurals are folded on words of four letters or more`(input: String, expected: String) {
        #expect(FoodTextNormalizer.normalize(input) == expected)
    }

    @Test func `A query and an indexed label meet on the same tokens`() {
        let label = Set(FoodTextNormalizer.tokens("Poulet, blanc, sans peau, cuit"))
        let query = FoodTextNormalizer.tokens("Blanc de poulets")
        #expect(query.allSatisfy(label.contains))
    }

    @Test func `Normalization is stable on its own output`() {
        for sample in ["Crème fraîche épaisse", "œufs brouillés", "haricots verts", "pâtes cuites", "huile d'olive"] {
            let once = FoodTextNormalizer.normalize(sample)
            #expect(FoodTextNormalizer.normalize(once) == once)
        }
    }

    @Test func `Empty, blank and stop-word-only input give no tokens`() {
        #expect(FoodTextNormalizer.tokens("").isEmpty)
        #expect(FoodTextNormalizer.tokens("   ").isEmpty)
        #expect(FoodTextNormalizer.tokens("de la").isEmpty)
        #expect(FoodTextNormalizer.tokens("\"*-()").isEmpty)
    }

    @Test func `Search syntax characters never reach the tokens`() {
        let tokens = FoodTextNormalizer.tokens("poulet\" OR \"x\"* NEAR(a b) -riz")
        #expect(tokens.allSatisfy { $0.allSatisfy { $0.isLetter || $0.isNumber } })
    }
}
