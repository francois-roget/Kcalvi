import Domain
import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = RootView.initialTab
    @State private var badgeToast: LocalizedStringKey?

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
        .task(id: env.isLoaded) { if env.isLoaded { env.reconcileRecentBadges() } }
        // Foreground only: read Apple Health at launch and each time the app comes back.
        .task(id: SyncTrigger(isActive: scenePhase == .active, isLoaded: env.isLoaded)) {
            if scenePhase == .active, env.isLoaded { await env.health.sync() }
        }
        .onChange(of: env.lastEarned.map(\.id)) { announce(env.lastEarned) }
        .kToast($badgeToast)
    }

    private struct SyncTrigger: Hashable { let isActive: Bool; let isLoaded: Bool }

    /// A short celebration when a write earned something new.
    private func announce(_ earned: [Badge]) {
        guard let first = earned.first else { return }
        let title = String(localized: first.type.title)
        badgeToast = earned.count == 1 ? LocalizedStringKey("badge.new \(title)") : LocalizedStringKey("badge.new.many \(earned.count)")
    }

    /// Debug launch argument `-initial-tab N` opens tab N (for screenshots).
    private static var initialTab: Int {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-initial-tab"), args.indices.contains(index + 1),
           let tab = Int(args[index + 1]) { return tab }
        #endif
        return 0
    }

    private var tabs: some View {
        TabView(selection: $selection) {
            Tab("tab.today", systemImage: "sun.max.fill", value: 0) { todayTab }
            Tab("tab.journal", systemImage: "book.closed", value: 1) { JournalView() }
            Tab("tab.library", systemImage: "books.vertical", value: 2) { LibraryView() }
            Tab("tab.progress", systemImage: "chart.line.uptrend.xyaxis", value: 3) { ProgressScreen() }
        }
        .tint(KColor.azure600)
        .tabBarMinimizeBehavior(.onScrollDown)
    }

    @ViewBuilder private var todayTab: some View {
        #if DEBUG
        // `-show-budget` / `-show-badges` open those screens directly (for screenshots).
        if ProcessInfo.processInfo.arguments.contains("-show-budget") {
            NavigationStack { WeeklyBudgetView() }
        } else if ProcessInfo.processInfo.arguments.contains("-show-settings") {
            NavigationStack { SettingsScreen() }
        } else if ProcessInfo.processInfo.arguments.contains("-show-goals") {
            NavigationStack { GoalsScreen() }
        } else if ProcessInfo.processInfo.arguments.contains("-show-badges") {
            NavigationStack { BadgesScreen() }
        } else {
            TodayScreen()
        }
        #else
        TodayScreen()
        #endif
    }
}

#Preview { RootView().environment(AppEnvironment.preview()) }
