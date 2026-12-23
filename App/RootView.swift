import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        Group {
            if !env.isLoaded {
                KColor.sand100.ignoresSafeArea()
            } else if env.profile == nil {
                OnboardingFlow()
            } else {
                tabs
            }
        }
        .task { await env.observeProfile() }
    }

    private var tabs: some View {
        TabView {
            Tab("tab.today", systemImage: "sun.max.fill") { TodayView() }
            Tab("tab.journal", systemImage: "book.closed") { placeholder("tab.journal") }
            Tab("tab.library", systemImage: "books.vertical") { placeholder("tab.library") }
            Tab("tab.progress", systemImage: "chart.line.uptrend.xyaxis") { placeholder("tab.progress") }
        }
        .tint(KColor.azure600)
        .tabBarMinimizeBehavior(.onScrollDown)
    }

    private func placeholder(_ title: LocalizedStringKey) -> some View {
        NavigationStack {
            KEmptyState(symbol: "hammer", title: "placeholder.title", message: "placeholder.message")
                .frame(maxHeight: .infinity)
                .background(KColor.sand100.ignoresSafeArea())
                .navigationTitle(title)
        }
    }
}

#Preview { RootView().environment(AppEnvironment.preview()) }
