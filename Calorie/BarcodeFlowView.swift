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
        NavigationStack { content }
    }

    @ViewBuilder
    private var content: some View {
        if case .found(let product) = phase {
            productForm(product)
        } else {
            CartoonForm(subtitle: "Scan a barcode", title: "Line it up!", onClose: { dismiss() }) {
                switch phase {
                case .scanning where BarcodeScanner.isAvailable:
                    BarcodeScanner { code in lookup(code) }
                        .frame(height: 380)
                        .clipShape(.rect(cornerRadius: 20))
                        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Cartoon.ink, lineWidth: 4) }
                        .containerValue(\.isBareRow, true)
                    Text("Hold the barcode inside the frame. It scans by itself.")
                        .font(Cartoon.script(18))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                case .scanning, .found:
                    CartoonNotice(symbol: "barcode.viewfinder", title: "Scanner unavailable",
                                  text: "Barcode scanning needs a real iPhone with camera access enabled in Settings.")
                case .loading:
                    ProgressView("Looking up product…").frame(maxWidth: .infinity).padding(.vertical, 20)
                case .notFound(let code):
                    CartoonNotice(symbol: "questionmark.circle.fill", title: "Product not found",
                                  text: "No nutrition data for \(code). Try a photo of the nutrition label, or use Quick add.",
                                  actionTitle: "Scan again") { phase = .scanning }
                case .failed(let message):
                    CartoonNotice(symbol: "wifi.exclamationmark", title: "Lookup failed", text: message,
                                  actionTitle: "Scan again") { phase = .scanning }
                }
            }
        }
    }

    private func productForm(_ product: ScannedProduct) -> some View {
        let draft = product.draft(grams: grams)
        return CartoonForm(subtitle: "Scan a barcode", onClose: { dismiss() }) {
            CartoonCount(calories: draft.calories)
                .containerValue(\.isBareRow, true)

            Section {
                Text(product.name).font(Cartoon.display(21)).kerning(0.4)
                if let serving = product.servingSizeText {
                    LabeledContent("Serving size", value: serving)
                }
            }

            Section("Amount") {
                LabeledContent("Grams") {
                    TextField("Grams", value: $grams, format: .number)
                        .keyboardType(.decimalPad)
                        .font(Cartoon.display(24))
                }
                if let serving = product.servingGrams {
                    HStack {
                        ForEach([0.5, 1, 2], id: \.self) { count in
                            Button(count == 0.5 ? "½ serving" : "\(Int(count)) serving\(count > 1 ? "s" : "")") {
                                grams = serving * count
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .buttonStyle(CartoonChipStyle(isSelected: grams == serving * count))
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            Section("Nutrition") {
                LabeledContent("Protein", value: draft.protein.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Carbs", value: draft.carbs.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Fat", value: draft.fat.formatted(.number.precision(.fractionLength(0))) + " g")
            }
        }
        .cartoonAction("Add \(draft.calories.formatted()) calories", isDisabled: grams <= 0, savesWork: true) {
            context.insert(FoodEntry(product.draft(grams: grams), timestamp: .logTimestamp(for: logDay)))
            Haptics.saved()
            dismiss()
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
