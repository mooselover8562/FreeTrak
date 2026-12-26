//
//  PhotoLoggingSetup.swift
//  Calorie
//

import SwiftUI
import UIKit

/// Guided key setup for photo and description logging. Google's free key is the default path;
/// people who already have an OpenAI or Claude key can switch. Place inside a Form.
struct PhotoLoggingSetup: View {
    /// Called with true once a key has been checked and works, false when it's cleared or fails.
    var onReadyChange: (Bool) -> Void = { _ in }

    @AppStorage(AIProvider.selectionKey) private var providerRaw = AIProvider.gemini.rawValue
    @State private var key = ""
    @State private var status: Status = .idle
    @State private var showOtherKeys = false

    private enum Status: Equatable {
        case idle, checking, ready
        case failed(String)
    }

    private var provider: AIProvider { AIProvider(rawValue: providerRaw) ?? .gemini }
    private var trimmedKey: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Group {
            if provider == .gemini {
                Section {
                    StepRow(number: 1) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Open Google AI Studio and sign in with your Google account.")
                            Link(destination: provider.keyURL) {
                                Label("Open Google AI Studio", systemImage: "arrow.up.right.square")
                                    .font(.body.weight(.semibold))
                            }
                        }
                    }
                    StepRow(number: 2) {
                        Text("Tap **Create API key**, then tap the copy button next to it.")
                    }
                    StepRow(number: 3) {
                        Text("Come back here and tap **Paste**.")
                    }
                } header: {
                    Text("Get Your Free Google Key")
                } footer: {
                    Text("It's free for everyday use and doesn't need a credit card.")
                }
            } else {
                Section {
                    StepRow(number: 1) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Create a key in your \(provider.displayName) account.")
                            Link(destination: provider.keyURL) {
                                Label("Open \(provider.displayName)", systemImage: "arrow.up.right.square")
                                    .font(.body.weight(.semibold))
                            }
                        }
                    }
                    StepRow(number: 2) {
                        Text("Copy it, come back here and tap **Paste**.")
                    }
                } header: {
                    Text("Use Your \(provider.displayName) Key")
                } footer: {
                    Text("\(provider.displayName) bills keys for what you use. A ChatGPT Plus or Claude Pro subscription doesn't include one.")
                }
            }

            Section {
                HStack(spacing: 12) {
                    SecureField("Your \(provider.displayName) key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.password)
                        .onSubmit(check)
                    Button("Paste", action: paste)
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
                statusRow
            }

            Section {
                if provider == .gemini {
                    DisclosureGroup("Already have an OpenAI or Claude key?", isExpanded: $showOtherKeys) {
                        Button("Use My OpenAI Key") { providerRaw = AIProvider.openai.rawValue }
                        Button("Use My Claude Key") { providerRaw = AIProvider.claude.rawValue }
                    }
                } else {
                    Button("Use a Free Google Key Instead") { providerRaw = AIProvider.gemini.rawValue }
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: providerRaw) {
            showOtherKeys = false
            load()
        }
        .onChange(of: key) { _, _ in
            Keychain.set(trimmedKey, for: provider.keychainAccount)
            status = .idle
            onReadyChange(false)
        }
        // Check a pasted or typed key automatically once the user stops typing.
        .task(id: key) {
            guard !trimmedKey.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            check()
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        switch status {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: 10) {
                ProgressView()
                Text("Checking your key…").foregroundStyle(.secondary)
            }
        case .ready:
            Label("You're all set", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.red)
        }
    }

    private func load() {
        key = provider.apiKey ?? ""
        status = .idle
    }

    private func paste() {
        if let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            key = text
        }
    }

    private func check() {
        let candidate = trimmedKey
        guard !candidate.isEmpty, status != .checking else { return }
        let target = provider
        status = .checking
        Task {
            do {
                let models = try await NutritionAI.verify(provider: target, apiKey: candidate)
                guard target == provider, candidate == trimmedKey else { return }
                // If the default model isn't on this account, quietly pick one that is.
                if !models.isEmpty && !models.contains(target.model) {
                    let pick = models.first { $0.contains("flash-lite") }
                        ?? models.first { $0.contains("flash") || $0.contains("mini") || $0.contains("sonnet") }
                        ?? models[0]
                    UserDefaults.standard.set(pick, forKey: target.modelDefaultsKey)
                }
                status = .ready
                onReadyChange(true)
            } catch {
                guard target == provider, candidate == trimmedKey else { return }
                status = .failed(friendlyMessage(for: error))
                onReadyChange(false)
            }
        }
    }

    private func friendlyMessage(for error: Error) -> String {
        if case .invalidKey = error as? NutritionAIError {
            return "That key didn't work. Make sure you copied the whole thing."
        }
        return error.localizedDescription
    }
}

private struct StepRow<Content: View>: View {
    let number: Int
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(.tint))
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            content
        }
        .padding(.vertical, 2)
    }
}
