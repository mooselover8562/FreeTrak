//
//  SettingsView.swift
//  Calorie
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("calorieGoal") private var goal = 2000

    var body: some View {
        NavigationStack {
            CartoonForm(subtitle: "Behind the counter", title: "Settings", onClose: { dismiss() }) {
                Section("Daily goal") {
                    GoalStepper(goal: $goal)
                    NavigationLink("Recalculate from body stats") { GoalCalculatorView() }
                        .buttonStyle(CartoonRowStyle(showsChevron: true))
                }

                AIProviderSection()

                Section("About") {
                    NavigationLink("Health sources") { SourcesView() }
                        .buttonStyle(CartoonRowStyle(showsChevron: true))
                    Link("Privacy policy", destination: AppLinks.privacyPolicy)
                        .buttonStyle(CartoonRowStyle(showsChevron: true))
                }

                Section {} footer: {
                    Text(Disclaimer.text)
                }
            }
        }
    }
}

/// Daily calories with round minus and plus buttons. Hold to keep going.
struct GoalStepper: View {
    @Binding var goal: Int
    /// Shown in place of the number when it already appears elsewhere on the screen.
    var label: String?
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    var body: some View {
        HStack {
            step("minus", by: -50)
            Spacer()
            if let label {
                Text(label).font(Cartoon.display(20))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(goal.formatted())
                        .font(Cartoon.display(32, relativeTo: .title))
                        .contentTransition(.numericText(value: Double(goal)))
                    Text("kcal").font(Cartoon.script(19))
                }
            }
            Spacer()
            step("plus", by: 50)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily goal")
        .accessibilityValue("\(goal) calories")
        .accessibilityAdjustableAction { change(by: $0 == .increment ? 50 : -50) }
    }

    private func step(_ symbol: String, by amount: Int) -> some View {
        Button { change(by: amount) } label: {
            CartoonBadge(symbol: symbol, fill: CartoonTheme(index: themeIndex).palette.tab, size: 44)
        }
        .buttonStyle(.cartoonPress)
        .buttonRepeatBehavior(.enabled)
    }

    private func change(by amount: Int) {
        let next = min(max(goal + amount, 1000), 5000)
        guard next != goal else { return }
        Haptics.tick()
        withAnimation(.snappy(duration: 0.15)) { goal = next }
    }
}

/// Pick Claude / OpenAI / Gemini, paste your own API key, and verify it.
struct AIProviderSection: View {
    /// Called whenever the key for the selected provider changes (including when switching providers).
    var onKeyChanged: (String) -> Void = { _ in }

    @AppStorage(AIProvider.selectionKey) private var providerRaw = AIProvider.gemini.rawValue

    private enum Status: Equatable {
        case unknown, checking, connected
        case failed(String)
    }

    @State private var apiKey = ""
    @State private var model = ""
    @State private var status: Status = .unknown
    @State private var availableModels: [String] = []

    private var provider: AIProvider { AIProvider(rawValue: providerRaw) ?? .gemini }

    var body: some View {
        Section {
            SegmentedPicker(title: "Provider", selection: $providerRaw,
                            options: AIProvider.setupOrder.map { ($0.rawValue, $0.displayName) })
                .onAppear(perform: load)
                .onChange(of: providerRaw) { load() }
                .onChange(of: apiKey) { _, newValue in
                    let key = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    Keychain.set(key, for: provider.keychainAccount)
                    onKeyChanged(key)
                    if status != .checking { status = .unknown }
                }
                .onChange(of: model) { _, newValue in
                    UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespaces), forKey: provider.modelDefaultsKey)
                }

            SecureField(provider.keyPlaceholder, text: $apiKey)
                .font(Cartoon.code)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit(verify)

            LabeledContent("Model") {
                TextField(provider.defaultModel, text: $model)
                    .font(Cartoon.code)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            if !availableModels.isEmpty {
                Menu {
                    ForEach(availableModels, id: \.self) { id in
                        Button {
                            model = id
                            status = .connected
                        } label: {
                            if id == provider.model {
                                Label(id, systemImage: "checkmark")
                            } else {
                                Text(id)
                            }
                        }
                    }
                } label: {
                    Label("Choose from your models", systemImage: "list.bullet")
                }
                .menuStyle(.button)
            }

            Button(action: verify) {
                HStack {
                    Text(status == .connected ? "Connected" : "Connect")
                    Spacer()
                    statusIcon
                }
            }
            .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty || status == .checking)

            if case .failed(let message) = status {
                Text(message)
                    .font(Cartoon.finePrint)
                    .foregroundStyle(Cartoon.red)
            }

            Link(provider == .gemini ? "Get a free Google key" : "Get a \(provider.displayName) key", destination: provider.keyURL)
                .buttonStyle(CartoonRowStyle(showsChevron: true))
            Link("View usage and billing", destination: provider.billingURL)
                .buttonStyle(CartoonRowStyle(showsChevron: true))
        } header: {
            Text("Photo and meal logging")
        } footer: {
            Text(provider == .gemini
                 ? "A free Google key covers everyday use. Your key stays on this iPhone."
                 : "\(provider.displayName) bills its keys separately from ChatGPT Plus or Claude Pro subscriptions. Your key stays on this iPhone.")
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch status {
        case .checking: ProgressView()
        case .connected: Image(systemName: "checkmark.circle.fill").foregroundStyle(Cartoon.green)
        case .failed: Image(systemName: "xmark.circle.fill").foregroundStyle(Cartoon.red)
        case .unknown: EmptyView()
        }
    }

    private func load() {
        apiKey = provider.apiKey ?? ""
        model = UserDefaults.standard.string(forKey: provider.modelDefaultsKey) ?? ""
        status = .unknown
        availableModels = []
    }

    private func verify() {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        let target = provider
        status = .checking
        Task {
            do {
                let models = try await NutritionAI.verify(provider: target, apiKey: key)
                guard target == provider else { return }
                availableModels = models
                if !models.isEmpty && !models.contains(target.model) {
                    status = .failed("Your key works, but model \"\(target.model)\" isn't available on your account. Choose one below.")
                } else {
                    status = .connected
                }
            } catch {
                if target == provider { status = .failed(error.localizedDescription) }
            }
        }
    }
}

enum Disclaimer {
    static let text = "FreeTrak is for general wellness, not medical advice. Calorie and nutrition numbers are estimates. Talk to a doctor or dietitian before making big changes to your diet, especially if you're pregnant, have a medical condition, or have a history of disordered eating."
}
