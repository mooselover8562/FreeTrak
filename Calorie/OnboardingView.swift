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
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: CartoonTheme { CartoonTheme(index: themeIndex) }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .welcome: welcome
                case .aboutYou: page("About you") { ProfileFields() }
                case .goal: page("Your goal") { WeightGoalFields() }
                case .activity: page("How active?") { ActivityFields() }
                case .target: targetStep
                case .photo: photoStep
                }
            }
            .transition(.opacity)
            .safeAreaInset(edge: .bottom) { footer }
        }
        .animation(reduceMotion ? nil : .snappy, value: step)
    }

    // MARK: - Chrome

    /// One step: back button, step count, progress and a title over its fields.
    private func page(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        CartoonForm(subtitle: "Step \(step.rawValue) of \(Step.allCases.count - 1)",
                    onClose: { go(to: Step(rawValue: step.rawValue - 1) ?? .welcome) }, closeIsBack: true) {
            VStack(spacing: 12) {
                progress
                CartoonTitle(text: title)
            }
            .containerValue(\.isBareRow, true)
            content()
        }
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(Step.allCases.dropFirst(), id: \.self) { item in
                Capsule()
                    .fill(item.rawValue <= step.rawValue ? theme.palette.button : Cartoon.cream)
                    .strokeBorder(Cartoon.ink, lineWidth: 2.5)
                    .frame(height: 14)
            }
        }
        .accessibilityHidden(true)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            CartoonActionButton(title: primaryTitle, action: primaryAction)
                .disabled(!canContinue)
            if step == .photo && !photoReady {
                Button("Skip for now") {
                    Haptics.light()
                    finish()
                }
                    .buttonStyle(CartoonChipStyle())
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
    }

    private var primaryTitle: String {
        switch step {
        case .welcome: "Get started"
        case .target: "Use \(customGoal.formatted()) a day"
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
        CartoonForm(subtitle: "Welcome to", title: "FreeTrak") {
            CartoonArt(theme: theme, left: 0.75)
                .frame(height: 190)
                .accessibilityHidden(true)
                .containerValue(\.isBareRow, true)
            Section {
                FeatureRow(symbol: "camera.fill", title: "Snap a photo",
                           detail: "Get calories and macros from a picture")
                FeatureRow(symbol: "text.bubble.fill", title: "Describe it",
                           detail: "Type what you ate, like “two eggs and toast”")
                FeatureRow(symbol: "barcode", title: "Scan a barcode",
                           detail: "Exact nutrition for packaged food")
                FeatureRow(symbol: "bolt.fill", title: "Quick add",
                           detail: "Just punch in a number")
            } footer: {
                Text("Let's set your daily goal. It takes about a minute.")
            }
        }
    }

    private var targetStep: some View {
        let plan = profile.plan
        return page("Your calories") {
            CartoonCount(calories: customGoal, caption: "Calories a day")
                .containerValue(\.isBareRow, true)
            Section {
                GoalStepper(goal: $customGoal, label: "Adjust")
                if customGoal != plan.target {
                    Button("Reset to recommended (\(plan.target.formatted()))") { customGoal = plan.target }
                }
            }
            PlanBreakdownSection(plan: plan)
            Section {} footer: {
                Text(Disclaimer.text)
            }
        }
    }

    private var photoStep: some View {
        page("Snap a meal") {
            Section {
                Text("Snap a photo or describe a meal to log it. To keep FreeTrak free, this uses your own free Google key.")
                    .font(Cartoon.finePrint)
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
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    var body: some View {
        HStack(spacing: 14) {
            CartoonBadge(symbol: symbol, fill: CartoonTheme(index: themeIndex).palette.tab).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Cartoon.display(19)).kerning(0.3)
                Text(detail).font(Cartoon.finePrint).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    OnboardingView()
}
