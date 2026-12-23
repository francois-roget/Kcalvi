import SwiftUI

@main
struct KcalviApp: App {
    @State private var environment: AppEnvironment?
    @State private var startupFailed = false

    init() {
        assert(KFont.isLoaded, "Manrope failed to load: check UIAppFonts and the bundled .ttf files")
        KFont.applyNavigationBarAppearance()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let environment {
                    RootView().environment(environment)
                } else if startupFailed {
                    KEmptyState(symbol: "exclamationmark.triangle", title: "startup.failed.title", message: "startup.failed.message")
                } else {
                    KColor.sand100.ignoresSafeArea()
                }
            }
            .environment(\.locale, Locale(identifier: "fr_BE"))
            .task {
                guard environment == nil else { return }
                do { environment = try AppEnvironment() } catch { startupFailed = true }
            }
        }
    }
}
