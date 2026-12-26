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
            CartoonForm(subtitle: "AI permission", title: "Send to \(provider.companyName)?", onClose: { dismiss() }) {
                Section {
                    Point(icon: "photo.fill", title: "What's sent",
                          text: "The meal photo you take or choose, any details you type about it, and meal descriptions you type. Nothing else: not your name, profile, weight or history.")
                    Point(icon: "building.2.fill", title: "Who it's sent to",
                          text: "\(provider.companyName), the AI service you set up, directly from this iPhone using your own key. FreeTrak's developer never sees it.")
                    Point(icon: "sparkles", title: "Why",
                          text: "\(provider.companyName)'s AI estimates the calories and macros so you don't have to type them.")
                    Point(icon: "doc.text.fill", title: "How it's handled",
                          text: "\(provider.companyName) processes it under its own privacy policy. Free plans may let \(provider.companyName) use what you send to improve its products.")
                } header: {
                    Text("Send meals to \(provider.companyName)?")
                } footer: {
                    Text("Nothing is sent until you tap Allow. You can still log meals by barcode or by hand without this.")
                }
                Section {
                    Link("\(provider.companyName) privacy policy", destination: provider.privacyURL)
                    Link("FreeTrak privacy policy", destination: AppLinks.privacyPolicy)
                }
                .buttonStyle(CartoonRowStyle(showsChevron: true))
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    CartoonActionButton(title: "Allow") {
                        provider.hasConsent = true
                        dismiss()
                        onAllow()
                    }
                    Button("Don't allow") { dismiss() }
                        .font(Cartoon.display(17))
                        .buttonStyle(CartoonChipStyle())
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
            }
        }
        .preferredColorScheme(.light)
        .presentationDetents([.large])
    }
}

private struct Point: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            CartoonBadge(symbol: icon, size: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Cartoon.display(19))
                Text(text).font(Cartoon.finePrint).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
