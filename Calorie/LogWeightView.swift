//
//  LogWeightView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Enter a weigh-in. One entry per day: logging the same day again replaces it.
struct LogWeightView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WeightEntry.date, order: .reverse) private var entries: [WeightEntry]
    @AppStorage(ProfileKey.usesMetric) private var usesMetric = Locale.current.measurementSystem == .metric
    @AppStorage(ProfileKey.weightKg) private var profileWeightKg = 70.0

    @State private var date = Date.now
    @State private var weightText = ""
    @FocusState private var focused: Bool

    private var kilograms: Double? {
        guard let value = Double(weightText.replacingOccurrences(of: ",", with: ".")) else { return nil }
        let kg = WeightFormat.kilograms(from: value, metric: usesMetric)
        return (20...400).contains(kg) ? kg : nil
    }

    private func entry(on day: Date) -> WeightEntry? {
        entries.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .firstTextBaseline) {
                        TextField(placeholder, text: $weightText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .focused($focused)
                        Text(WeightFormat.unit(metric: usesMetric))
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Weigh yourself at the same time each day for the most consistent trend.")
                }

                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                }
            }
            .navigationTitle(entry(on: date) == nil ? "Log Weight" : "Update Weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(kilograms == nil)
                }
            }
            .onAppear {
                prefill()
                focused = true
            }
            .onChange(of: date) { prefill() }
        }
        .presentationDetents([.medium])
    }

    /// Last logged weight as a hint, so you only type what changed.
    private var placeholder: String {
        entries.first.map {
            WeightFormat.value($0.kilograms, metric: usesMetric).formatted(.number.precision(.fractionLength(1)))
        } ?? "0.0"
    }

    private func prefill() {
        if let existing = entry(on: date) {
            weightText = WeightFormat.value(existing.kilograms, metric: usesMetric)
                .formatted(.number.precision(.fractionLength(1)).grouping(.never))
        } else {
            weightText = ""
        }
    }

    private func save() {
        guard let kg = kilograms else { return }
        if let existing = entry(on: date) {
            existing.kilograms = kg
        } else {
            context.insert(WeightEntry(date: date, kilograms: kg))
        }
        // Keep the profile current so goal recalculation uses the latest weight.
        let day = Calendar.current.startOfDay(for: date)
        if entries.allSatisfy({ $0.date <= day }) {
            profileWeightKg = kg
        }
        dismiss()
    }
}
