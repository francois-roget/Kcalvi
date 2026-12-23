import Testing
@testable import Kcalvi

struct SmokeTests {
    @Test @MainActor func `Root view builds with an environment`() throws {
        let env = try AppEnvironment(inMemory: true)
        _ = RootView().environment(env)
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
