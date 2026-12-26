//
//  PhotoLogView.swift
//  Calorie
//

import SwiftUI

/// Shows the captured photo, lets the user add context, then hands the AI estimate to review.
struct PhotoLogView: View {
    let image: UIImage

    @Environment(\.dismiss) private var dismiss
    @State private var hint = ""
    @State private var isAnalyzing = false
    @State private var failure: Error?
    @State private var draft: DraftEntry?
    @State private var showSettings = false
    @State private var consentProvider: AIProvider?

    var body: some View {
        NavigationStack {
            Group {
                if let draft {
                    ReviewEntryView(draft: draft) { dismiss() }
                } else {
                    analyzeForm
                }
            }
            .navigationTitle(draft == nil ? "Log Photo" : "Review")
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

    private var analyzeForm: some View {
        Form {
            Section {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 260)
                    .clipped()
                    .listRowInsets(EdgeInsets())
            }

            Section {
                TextField("e.g. 2 eggs cooked in butter, large portion", text: $hint, axis: .vertical)
                    .lineLimit(1...4)
            } header: {
                Text("Details (optional)")
            } footer: {
                Text("Portion sizes and hidden ingredients like oil or sauces make the estimate more accurate.")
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
                            Text("Analyzing…").padding(.leading, 6)
                        } else {
                            Label("Analyze Meal", systemImage: "sparkles")
                        }
                        Spacer()
                    }
                    .font(.headline)
                }
                .disabled(isAnalyzing)
            }
        }
    }

    private func analyze() {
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
                draft = try await NutritionAI.estimate(from: image, hint: hint, provider: provider).draft(source: .photo)
            } catch {
                failure = error
            }
        }
    }
}
