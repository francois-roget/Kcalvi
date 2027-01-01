import Domain
import SwiftUI

/// Settings (design 2q): profile, calorie goal, access to detailed goals, data reset.
struct SettingsScreen: View {
    @Environment(AppEnvironment.self) private var env
    @State private var confirmReset = false
    @State private var error: DomainError?
    @State private var showGoals = false
    @State private var showSources = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.blockGap) {
                if let profile = env.profile {
                    profileCard(profile)
                    goalSection(profile)
                }
                section("settings.goals") {
                    KListCard {
                        Button { showGoals = true } label: {
                            KListRow(title: Text("settings.goals.edit"), detail: Text("settings.goals.detail")) {
                                Image(systemName: "chevron.right").foregroundStyle(KColor.textTertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                section("settings.health") { healthCard }
                section("settings.data") {
                    KListCard {
                        Button { showSources = true } label: {
                            KListRow(title: Text("settings.sources"), detail: Text("settings.sources.detail")) {
                                Image(systemName: "chevron.right").foregroundStyle(KColor.textTertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(.plain)
                        Button { confirmReset = true } label: {
                            KListRow(title: Text("settings.reset").foregroundStyle(KColor.terracotta600), detail: Text("settings.reset.detail")) {
                                EmptyView()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let error {
                    Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                }
                Text("settings.footer")
                    .font(.custom(KFont.family, size: 11.5, relativeTo: .caption2).weight(.medium))
                    .foregroundStyle(KColor.textQuaternary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle("settings.title")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showGoals) { GoalsScreen() }
        .navigationDestination(isPresented: $showSources) { DataSourcesScreen() }
        // An alert keeps both choices visible (an anchored confirmation dialog hides Cancel on iOS 27).
        .alert("settings.reset.confirm", isPresented: $confirmReset) {
            Button("settings.reset.action", role: .destructive) {
                do throws(DomainError) { try env.eraseAllData() } catch { self.error = error }
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text("settings.reset.message")
        }
    }

    // MARK: Pieces

    private func profileCard(_ profile: UserProfile) -> some View {
        let bmr = calculateBMR(sex: profile.sex, weightKg: profile.currentWeight, heightCm: profile.height, age: Double(profile.age))
        let rate = impliedWeeklyRate(maintenance: calculateTDEE(bmr: bmr, activityLevel: profile.activityLevel).rounded(), dailyGoal: profile.dailyCalorieGoal)
        return KCard(tone: .dark, radius: KRadius.xxxl) {
            HStack(spacing: 12) {
                Text(profile.name.prefix(1).uppercased())
                    .font(KFont.title).foregroundStyle(KColor.ink900)
                    .frame(width: 40, height: 40)
                    .background(KColor.azure400, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.name).font(KFont.h2).foregroundStyle(.white)
                    paceLabel(profile: profile, rate: rate).font(KFont.caption).foregroundStyle(KColor.onDarkMuted)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func paceLabel(profile: UserProfile, rate: Double) -> Text {
        let amount = Text(abs(rate), format: .number.precision(.fractionLength(0...2)))
        if profile.targetWeight < profile.currentWeight { return Text("settings.pace.loss \(amount)") }
        if profile.targetWeight > profile.currentWeight { return Text("settings.pace.gain \(amount)") }
        return Text("settings.pace.maintain")
    }

    private func goalSection(_ profile: UserProfile) -> some View {
        section("settings.calorie_goal") {
            KCard(tone: .light) {
                HStack(spacing: 12) {
                    KStepButton(symbol: "minus", label: "settings.goal.decrease") { change(-1) }
                    VStack(spacing: 2) {
                        Text("settings.goal.value \(Text(profile.dailyCalorieGoal, format: .number.precision(.fractionLength(0))))")
                            .font(KFont.h1).foregroundStyle(KColor.textPrimary)
                            .contentTransition(.numericText())
                        Text("settings.goal.week \(Text(calculateWeeklyBudget(dailyGoal: profile.dailyCalorieGoal), format: .number.precision(.fractionLength(0))))")
                            .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.updatesFrequently)
                    KStepButton(symbol: "plus", label: "settings.goal.increase") { change(1) }
                }
            }
            .animation(.snappy, value: profile.dailyCalorieGoal)
        }
    }

    private func change(_ steps: Int) {
        do throws(DomainError) {
            try env.adjustDailyGoal(steps: steps)
            error = nil
        } catch {
            self.error = error
        }
    }


    /// Apple Santé: read only, foreground only, off until the user turns it on.
    private var healthCard: some View {
        KListCard {
            KListRow(title: Text("settings.health.title"), detail: healthDetail) {
                Toggle("settings.health.title", isOn: Binding(
                    get: { env.health.isEnabled },
                    set: { value in Task { await env.health.setEnabled(value) } }
                ))
                .labelsHidden()
                .accessibilityIdentifier("health-toggle")
            }
        }
    }

    private var healthDetail: Text {
        switch env.health.state {
        case .off: Text("settings.health.off")
        case .syncing: Text("settings.health.syncing")
        case .noData: Text("settings.health.no_data")
        case .synced(let date): Text("settings.health.synced \(Text(date, format: .dateTime.day().month().hour().minute()))")
        case .failed(let error): Text(verbatim: error.localizedText)
        }
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
            content()
        }
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(AppEnvironment.preview(profile: UserProfile(
            name: "Alex", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 85, currentWeight: 82, targetWeight: 78, sex: .male, age: 40, height: 180, activityLevel: .light
        )))
}
