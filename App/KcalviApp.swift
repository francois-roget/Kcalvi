import SwiftUI

@main
struct KcalviApp: App {
    init() {
        assert(KFont.isLoaded, "Manrope failed to load: check UIAppFonts and the bundled .ttf files")
        KFont.applyNavigationBarAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, Locale(identifier: "fr_BE"))
        }
    }
}
