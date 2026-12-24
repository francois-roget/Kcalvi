import Domain
import SwiftUI

/// Badges and streak (design 2p): earned with a count, then those still to unlock.
struct BadgesScreen: View {
    @Environment(AppEnvironment.self) private var env
    @State private var badges: [Badge] = []
    @State private var streak = Streak(current: 0, best: 0)

    private var counts: [BadgeType: Int] {
        Dictionary(badges.map { ($0.type, 1) }, uniquingKeysWith: +)
    }

    private var earned: [BadgeType] { BadgeType.allCases.filter { counts[$0] != nil } }
    private var locked: [BadgeType] { BadgeType.allCases.filter { counts[$0] == nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.blockGap) {
                hero
                if !earned.isEmpty {
                    section("badges.earned") {
                        KListCard {
                            ForEach(earned) { type in
                                KListRow(title: Text(type.title), detail: Text(type.detail)) {
                                    HStack(spacing: 10) {
                                        Text("badges.count \(counts[type] ?? 0)")
                                            .font(KFont.title).foregroundStyle(type.tint)
                                        icon(type)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
                if !locked.isEmpty {
                    section("badges.locked") {
                        VStack(spacing: 8) {
                            ForEach(locked) { type in
                                KCard(tone: .muted, radius: KRadius.xl) {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(type.title).font(KFont.rowTitle).foregroundStyle(KColor.textSecondary)
                                            Text(type.detail).font(KFont.caption).foregroundStyle(KColor.textTertiary)
                                        }
                                        Spacer(minLength: 8)
                                        Image(systemName: "lock.fill").foregroundStyle(KColor.textTertiary)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
                KCard(tone: .info) {
                    Text("badges.footnote").font(KFont.caption).foregroundStyle(KColor.textPrimary)
                }
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle("badges.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            for await result in env.badges.observeAll() {
                badges = result
                streak = env.currentStreak()
            }
        }
    }

    private var hero: some View {
        KCard(tone: .dark, radius: KRadius.xxxl) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("badges.streak").font(KFont.bodySm).foregroundStyle(KColor.onDarkMuted)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "flame.fill").foregroundStyle(KColor.terracotta300).accessibilityHidden(true)
                        Text("badges.days \(streak.current)").font(KFont.stat).foregroundStyle(.white)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("badges.record").font(KFont.micro).foregroundStyle(KColor.onDarkSubtle)
                    Text("badges.days \(streak.best)").font(KFont.tileValue).foregroundStyle(KColor.terracotta300)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
            content()
        }
    }

    private func icon(_ type: BadgeType) -> some View {
        Image(systemName: type.symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(type.tint)
            .frame(width: 36, height: 36)
            .background(type.tintBackground, in: .kRounded(KRadius.md))
            .accessibilityHidden(true)
    }
}

#Preview { NavigationStack { BadgesScreen() }.environment(AppEnvironment.preview()) }
