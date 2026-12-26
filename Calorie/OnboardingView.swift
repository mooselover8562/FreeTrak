//
//  OnboardingView.swift
//  Calorie
//

import SwiftUI

/// First-launch flow: body stats → goal and pace → activity → calorie target → optional photo logging setup.
struct OnboardingView: View {
    @AppStorage(ProfileKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @AppStorage(ProfileKey.calorieGoal) private var calorieGoal = 2000
    private var profile = StoredProfile()

    private enum Step: Int, CaseIterable {
        case welcome, aboutYou, goal, activity, target, photo
    }

    @State private var step: Step = .welcome
    @State private var customGoal = 2000
    @State private var photoReady = false

    var body: some View {
        VStack(spacing: 0) {
            if step != .welcome { header }

            Group {
                switch step {
                case .welcome: welcome
                case .aboutYou: Form { ProfileFields() }
                case .goal: Form { WeightGoalFields() }
                case .activity: Form { ActivityFields() }
                case .target: targetStep
                case .photo: photoStep
                }
            }
            .frame(maxHeight: .infinity)
            .transition(.opacity)

            footer
        }
        .background(Color(.systemGroupedBackground))
        .animation(.snappy, value: step)
    }

    // MARK: - Chrome

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    go(to: Step(rawValue: step.rawValue - 1) ?? .welcome)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3.weight(.semibold))
                        .frame(width: 32, height: 32)
                }
                Spacer()
            }
            HStack(spacing: 6) {
                ForEach(Step.allCases.dropFirst(), id: \.self) { s in
                    Capsule()
                        .fill(s.rawValue <= step.rawValue ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(height: 4)
                }
            }
            Text(title)
                .font(.largeTitle.bold())
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var title: String {
        switch step {
        case .welcome: ""
        case .aboutYou: "About You"
        case .goal: "Your Goal"
        case .activity: "Your Activity"
        case .target: "Your Daily Calories"
        case .photo: "Log Meals with a Photo"
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button(action: primaryAction) {
                Text(primaryTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!canContinue)

            if step == .photo && !photoReady {
                Button("Skip for Now") { finish() }
                    .padding(.vertical, 6)
            }
        }
        .padding()
    }

    private var primaryTitle: String {
        switch step {
        case .welcome: "Get Started"
        case .target: "Use \(customGoal) kcal"
        case .photo: "Finish"
        default: "Continue"
        }
    }

    private var canContinue: Bool {
        switch step {
        case .aboutYou: profile.isValid
        case .photo: photoReady
        default: true
        }
    }

    private func primaryAction() {
        switch step {
        case .welcome: go(to: .aboutYou)
        case .aboutYou: go(to: .goal)
        case .goal: go(to: .activity)
        case .activity: go(to: .target)
        case .target:
            calorieGoal = customGoal
            go(to: .photo)
        case .photo: finish()
        }
    }

    private func go(to next: Step) {
        // Recompute the recommendation each time we land on the goal step, in case stats changed.
        if next == .target { customGoal = profile.plan.target }
        step = next
    }

    private func finish() {
        hasCompletedOnboarding = true
    }

    // MARK: - Steps

    private var welcome: some View {
        VStack(spacing: 32) {
            Spacer()
            Image(systemName: "fork.knife.circle.fill")
                .font(.system(size: 88))
                .foregroundStyle(.tint)
            VStack(spacing: 8) {
                Text("Welcome to FreeTrak")
                    .font(.largeTitle.bold())
                Text("Let's set your daily goal. It takes about a minute.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 20) {
                FeatureRow(symbol: "camera.fill", title: "Snap a photo",
                           detail: "Get calories and macros from a picture")
                FeatureRow(symbol: "text.bubble.fill", title: "Describe it",
                           detail: "Type what you ate, like \"two eggs and toast\"")
                FeatureRow(symbol: "barcode.viewfinder", title: "Scan a barcode",
                           detail: "Exact nutrition for packaged food")
                FeatureRow(symbol: "bolt.fill", title: "Quick log",
                           detail: "Just type a number")
            }
            .padding(.horizontal, 32)
            Spacer()
        }
        .padding()
    }

    private var targetStep: some View {
        let plan = profile.plan
        return Form {
            Section {
                VStack(spacing: 4) {
                    Text("\(customGoal)")
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy, value: customGoal)
                    Text("calories per day")
                        .foregroundStyle(.secondary)
                    if customGoal != plan.target {
                        Button("Reset to recommended (\(plan.target))") { customGoal = plan.target }
                            .font(.footnote)
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)

                Stepper("Adjust", value: $customGoal, in: 1000...5000, step: 50)
            }
            PlanBreakdownSection(plan: plan)
            Section {} footer: {
                Text(Disclaimer.text)
            }
        }
    }

    private var photoStep: some View {
        Form {
            Section {
                Text("Snap a photo or describe a meal to log it. To keep FreeTrak free, this uses your own free Google key.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
            } footer: {
                Text("Optional. You can set it up later in Settings.")
            }
            PhotoLoggingSetup { photoReady = $0 }
        }
    }
}

private struct FeatureRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    OnboardingView()
}
