import Testing
@testable import Kcalvi

struct SmokeTests {
    @Test @MainActor func `Root view builds`() {
        _ = RootView().body
    }
}
