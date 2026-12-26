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
                    ReviewEntryView(draft: draft) { dismiss() }
                } else {
                    describeForm
                }
            }
            .navigationTitle(draft == nil ? "Describe Meal" : "Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .interactiveDismissDisabled(isAnalyzing)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(item: $consentProvider) { AIConsentView(provider: $0, onAllow: analyze) }
    }

    private var describeForm: some View {
        Form {
            Section {
                TextField("e.g. 2 scrambled eggs, a slice of sourdough with butter, and an oat milk latte",
                          text: $description, axis: .vertical)
                    .lineLimit(4...10)
                    .focused($focused)
            } header: {
                Text("What did you eat?")
            } footer: {
                Text("Include amounts and how it was cooked for a better estimate. Restaurant and brand names help too.")
            }

            if let failure {
                AIErrorSection(error: failure) { showSettings = true }
            }

            Section {
                Button(action: analyze) {
                    HStack {
                        Spacer()
                        if isAnalyzing {
                            ProgressView()
                            Text("Estimating…").padding(.leading, 6)
                        } else {
                            Label("Estimate Calories", systemImage: "sparkles")
                        }
                        Spacer()
                    }
                    .font(.headline)
                }
                .disabled(!canAnalyze)
            }
        }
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
