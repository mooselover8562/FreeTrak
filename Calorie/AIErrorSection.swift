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
                        .font(Retro.display(17))
                        .foregroundStyle(Retro.alert)
                    Text(aiError.localizedDescription)
                        .font(Retro.finePrint)
                    Text("You can still log this meal with Scan or Quick Log.")
                        .font(Retro.finePrint)
                        .foregroundStyle(Retro.dim)
                }
                Link("Open \(provider.displayName) Billing", destination: provider.billingURL)
            } else {
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                    .font(Retro.finePrint)
                    .foregroundStyle(Retro.alert)
            }
            switch aiError {
            case .notConnected, .invalidKey:
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(RetroRowStyle(showsChevron: true))
            default:
                EmptyView()
            }
        }
    }
}
