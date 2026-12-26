//
//  AIConsent.swift
//  Calorie
//
//  Asks the user's permission before a meal photo or description is first sent to an AI provider.
//

import SwiftUI

extension AIProvider {
    var companyName: String {
        switch self {
        case .claude: "Anthropic"
        case .openai: "OpenAI"
        case .gemini: "Google"
        }
    }

    var privacyURL: URL {
        switch self {
        case .claude: URL(string: "https://www.anthropic.com/legal/privacy")!
        case .openai: URL(string: "https://openai.com/policies/privacy-policy")!
        case .gemini: URL(string: "https://policies.google.com/privacy")!
        }
    }

    private var consentKey: String { "aiConsent.\(rawValue)" }

    /// Whether the user has agreed to send meal photos and descriptions to this provider.
    var hasConsent: Bool {
        get { UserDefaults.standard.bool(forKey: consentKey) }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: consentKey) }
    }
}

enum AppLinks {
    static let privacyPolicy = URL(string: "https://freetrakprivacy.netlify.app/")!
}

/// Explains what is sent and to whom, and asks for permission. Shown before the first AI request
/// to each provider.
struct AIConsentView: View {
    let provider: AIProvider
    let onAllow: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image(systemName: "hand.raised.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)

                    Text("Send Meals to \(provider.companyName)?")
                        .font(.title2.bold())

                    VStack(alignment: .leading, spacing: 14) {
                        Point(icon: "photo", title: "What's sent",
                              text: "The meal photo you take or choose, any details you type about it, and meal descriptions you type. Nothing else: not your name, profile, weight or history.")
                        Point(icon: "building.2", title: "Who it's sent to",
                              text: "\(provider.companyName), the AI service you set up, directly from this iPhone using your own key. FreeTrak's developer never sees it.")
                        Point(icon: "sparkles", title: "Why",
                              text: "\(provider.companyName)'s AI estimates the calories and macros so you don't have to type them.")
                        Point(icon: "doc.text", title: "How it's handled",
                              text: "\(provider.companyName) processes it under its own privacy policy. Free plans may let \(provider.companyName) use what you send to improve its products.")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Link("\(provider.companyName) Privacy Policy", destination: provider.privacyURL)
                        Link("FreeTrak Privacy Policy", destination: AppLinks.privacyPolicy)
                    }
                    .font(.subheadline.weight(.semibold))

                    Text("Nothing is sent until you tap Allow. You can still log meals by barcode or by hand without this.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        provider.hasConsent = true
                        dismiss()
                        onAllow()
                    } label: {
                        Text("Allow").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Don't Allow") { dismiss() }
                        .padding(.vertical, 6)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
                .background(.bar)
            }
        }
        .presentationDetents([.large])
    }
}

private struct Point: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
