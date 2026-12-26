//
//  TextLogView.swift
//  Calorie
//

import SwiftUI

/// Type what you ate; the AI estimates it, then the user reviews before saving.
struct TextLogView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var description = ""
    @State private var isAnalyzing = false
    @State private var failure: Error?
    @State private var draft: DraftEntry?
    @State private var showSettings = false
    @State private var consentProvider: AIProvider?
    @FocusState private var focused: Bool

    private var canAnalyze: Bool {
        !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isAnalyzing
    }

    var body: some View {
        NavigationStack {
            Group {
                if let draft {
                    ReviewEntryView(draft: draft, onClose: { dismiss() }) { dismiss() }
                } else {
                    describeForm
                }
            }
        }
        .interactiveDismissDisabled(isAnalyzing)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(item: $consentProvider) { AIConsentView(provider: $0, onAllow: analyze) }
    }

    private var describeForm: some View {
        CartoonForm(subtitle: "Describe a meal", title: "What did you eat?", onClose: { dismiss() }) {
            Section {
                TextField("e.g. 2 scrambled eggs, a slice of sourdough with butter, and an oat milk latte",
                          text: $description, axis: .vertical)
                    .font(Cartoon.script(21))
                    .lineSpacing(5)
                    .lineLimit(4...10)
                    .padding(.vertical, 6)
                    .focused($focused)
            } footer: {
                Text("Include amounts and how it was cooked for a better estimate. Restaurant and brand names help too.")
            }

            if let failure {
                AIErrorSection(error: failure) { showSettings = true }
            }
        }
        .cartoonAction(isAnalyzing ? "Estimating…" : "Estimate calories", isBusy: isAnalyzing, isDisabled: !canAnalyze,
                       action: analyze)
        .onAppear { focused = true }
    }

    private func analyze() {
        guard canAnalyze else { return }
        focused = false
        let provider = AIProvider.current
        // Ask before the first meal is sent to this provider.
        if provider.apiKey != nil && !provider.hasConsent {
            consentProvider = provider
            return
        }
        isAnalyzing = true
        failure = nil
        Task {
            defer { isAnalyzing = false }
            do {
                draft = try await NutritionAI.estimate(fromDescription: description, provider: provider)
                    .draft(source: .text)
            } catch {
                failure = error
            }
        }
    }
}
