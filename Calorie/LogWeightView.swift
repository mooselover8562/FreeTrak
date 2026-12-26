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

    @State private var date: Date
    @State private var weightText = ""
    @State private var confirmDelete = false
    @FocusState private var focused: Bool

    init(date: Date = .now) {
        _date = State(initialValue: date)
    }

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
            CartoonForm(subtitle: entry(on: date) == nil ? "Log weight" : "Update weight", onClose: { dismiss() }) {
                Section {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        TextField(placeholder, text: $weightText)
                            .keyboardType(.decimalPad)
                            .font(Cartoon.display(64, relativeTo: .largeTitle))
                            .multilineTextAlignment(.center)
                            .fixedSize()
                            .focused($focused)
                            .accessibilityLabel("Weight")
                        Text(WeightFormat.unit(metric: usesMetric)).font(Cartoon.script(26))
                    }
                    .frame(maxWidth: .infinity)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                } footer: {
                    Text("Weigh yourself at the same time each day for the most consistent trend.")
                }

                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    if entry(on: date) != nil {
                        Button("Delete weigh-in", role: .destructive) { confirmDelete = true }
                            .confirmationDialog("Delete this weigh-in?", isPresented: $confirmDelete, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) {
                                    if let existing = entry(on: date) { context.delete(existing) }
                                    Haptics.removed()
                                    dismiss()
                                }
                            }
                    }
                }
            }
            .cartoonAction("Save", isDisabled: kilograms == nil, savesWork: true, action: save)
            .onAppear {
                prefill()
                focused = true
            }
            .onChange(of: date) { prefill() }
        }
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
        Haptics.saved()
        dismiss()
    }
}
