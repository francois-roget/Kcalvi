import SwiftUI

struct OnboardingFlow: View {
    @Environment(AppEnvironment.self) private var env
    @State private var model = OnboardingModel()

    var body: some View {
        ZStack {
            switch model.step {
            case .welcome:
                WelcomeView { go(.profile) }
            case .profile:
                ProfileSetupView(model: model, onContinue: { go(.goal) }, onBack: { go(.welcome) })
            case .goal:
                GoalSetupView(model: model, onFinish: { model.finish(using: env.profiles) }, onBack: { go(.profile) })
            }
        }
    }

    private func go(_ step: OnboardingModel.Step) {
        withAnimation(.easeInOut(duration: 0.25)) { model.step = step }
    }
}

#Preview("Onboarding") {
    OnboardingFlow().environment(AppEnvironment.preview())
}
