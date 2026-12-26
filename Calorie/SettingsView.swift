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
            Form {
                Section("Daily Goal") {
                    Stepper(value: $goal, in: 1000...5000, step: 50) {
                        Text("\(goal) kcal").monospacedDigit()
                    }
                    NavigationLink("Recalculate from Body Stats") { GoalCalculatorView() }
                }

                AIProviderSection()

                Section("About") {
                    NavigationLink("Health Sources") { SourcesView() }
                    Link("Privacy Policy", destination: AppLinks.privacyPolicy)
                }

                Section {} footer: {
                    Text(Disclaimer.text)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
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
            Picker("Provider", selection: $providerRaw) {
                ForEach(AIProvider.setupOrder) { Text($0.displayName).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            SecureField(provider.keyPlaceholder, text: $apiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit(verify)

            LabeledContent("Model") {
                TextField(provider.defaultModel, text: $model)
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
                    Label("Choose from your available models", systemImage: "list.bullet")
                }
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
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            Link(provider == .gemini ? "Get a free Google key" : "Get a \(provider.displayName) key", destination: provider.keyURL)
            Link("View usage & billing", destination: provider.billingURL)
        } header: {
            Text("Photo and Meal Logging")
        } footer: {
            Text(provider == .gemini
                 ? "A free Google key covers everyday use. Your key stays on this iPhone."
                 : "\(provider.displayName) bills its keys separately from ChatGPT Plus or Claude Pro subscriptions. Your key stays on this iPhone.")
        }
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
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch status {
        case .checking: ProgressView()
        case .connected: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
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
