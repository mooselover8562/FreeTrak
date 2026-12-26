//
//  AIErrorSection.swift
//  Calorie
//

import SwiftUI

/// Form section explaining an AI failure: usage limits get a billing link, key problems get a Settings button.
struct AIErrorSection: View {
    let error: Error
    let onOpenSettings: () -> Void

    var body: some View {
        let aiError = error as? NutritionAIError
        Section {
            if let aiError, aiError.isLimit, let provider = aiError.provider {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Limit Reached", systemImage: "gauge.with.dots.needle.100percent")
                        .font(Cartoon.display(19))
                        .foregroundStyle(Cartoon.red)
                    Text(aiError.localizedDescription)
                        .font(Cartoon.finePrint)
                    Text("You can still log this meal with Scan or Quick Log.")
                        .font(Cartoon.finePrint)
                        .foregroundStyle(.secondary)
                }
                Link("Open \(provider.displayName) Billing", destination: provider.billingURL)
            } else {
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                    .font(Cartoon.finePrint)
                    .foregroundStyle(Cartoon.red)
            }
            switch aiError {
            case .notConnected, .invalidKey:
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(CartoonRowStyle(showsChevron: true))
            default:
                EmptyView()
            }
        }
    }
}
