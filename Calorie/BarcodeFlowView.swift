//
//  BarcodeFlowView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Scan → look up on Open Food Facts → pick an amount → save.
struct BarcodeFlowView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.logDay) private var logDay
    @Environment(\.dismiss) private var dismiss

    private enum Phase {
        case scanning
        case loading
        case found(ScannedProduct)
        case notFound(String)
        case failed(String)
    }

    @State private var phase: Phase = .scanning
    @State private var grams: Double = 100

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Scan Barcode")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    if case .found(let product) = phase {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                context.insert(FoodEntry(product.draft(grams: grams), timestamp: .logTimestamp(for: logDay)))
                                dismiss()
                            }
                            .disabled(grams <= 0)
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .scanning:
            if BarcodeScanner.isAvailable {
                BarcodeScanner { code in lookup(code) }
                    .ignoresSafeArea(edges: .bottom)
            } else {
                ContentUnavailableView("Scanner Unavailable", systemImage: "barcode.viewfinder",
                                       description: Text("Barcode scanning needs a real iPhone with camera access enabled in Settings."))
            }
        case .loading:
            ProgressView("Looking up product…")
        case .found(let product):
            productForm(product)
        case .notFound(let code):
            ContentUnavailableView {
                Label("Product Not Found", systemImage: "questionmark.circle")
            } description: {
                Text("No nutrition data for \(code). Try a photo of the nutrition label, or use Quick Log.")
            } actions: {
                Button("Scan Again") { phase = .scanning }
            }
        case .failed(let message):
            ContentUnavailableView {
                Label("Lookup Failed", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Scan Again") { phase = .scanning }
            }
        }
    }

    private func productForm(_ product: ScannedProduct) -> some View {
        let draft = product.draft(grams: grams)
        return Form {
            Section {
                Text(product.name).font(.headline)
                if let serving = product.servingSizeText {
                    LabeledContent("Serving size", value: serving)
                }
            }

            Section("Amount") {
                HStack {
                    TextField("Grams", value: $grams, format: .number)
                        .keyboardType(.decimalPad)
                    Text("g").foregroundStyle(.secondary)
                }
                if let serving = product.servingGrams {
                    HStack {
                        ForEach([0.5, 1, 2], id: \.self) { count in
                            Button(count == 0.5 ? "½ serving" : "\(Int(count)) serving\(count > 1 ? "s" : "")") {
                                grams = serving * count
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }

            Section("Nutrition") {
                LabeledContent("Calories", value: "\(draft.calories) kcal")
                LabeledContent("Protein", value: draft.protein.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Carbs", value: draft.carbs.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Fat", value: draft.fat.formatted(.number.precision(.fractionLength(0))) + " g")
            }
        }
    }

    private func lookup(_ code: String) {
        phase = .loading
        Task {
            do {
                if let product = try await FoodDatabase.lookup(barcode: code) {
                    grams = product.servingGrams ?? 100
                    phase = .found(product)
                } else {
                    phase = .notFound(code)
                }
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
