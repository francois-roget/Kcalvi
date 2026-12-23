import Testing
@testable import Kcalvi

struct SmokeTests {
    @Test @MainActor func `Root view builds`() {
        _ = RootView().body
    }
}

struct DesignSystemTests {
    @Test @MainActor func `Manrope is bundled and registered`() {
        #expect(KFont.isLoaded)
    }

    @Test @MainActor func `Today screen builds with sample data`() {
        _ = TodayView().body
    }
}
