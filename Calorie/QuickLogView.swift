//
//  QuickLogView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Type a calorie number, hit Add.
struct QuickLogView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.logDay) private var logDay
    @Environment(\.dismiss) private var dismiss
    @State private var calories = ""
    @State private var name = ""
    @FocusState private var caloriesFocused: Bool

    private var kcal: Int? {
        guard let value = Int(calories), value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .firstTextBaseline) {
                        TextField("0", text: $calories)
                            .keyboardType(.numberPad)
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .focused($caloriesFocused)
                        Text("kcal").foregroundStyle(.secondary)
                    }
                }
                Section {
                    TextField("Label (optional)", text: $name)
                }
            }
            .navigationTitle("Quick Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: add).disabled(kcal == nil)
                }
            }
            .onAppear { caloriesFocused = true }
        }
        .presentationDetents([.medium])
    }

    private func add() {
        guard let kcal else { return }
        let label = name.trimmingCharacters(in: .whitespaces)
        context.insert(FoodEntry(name: label.isEmpty ? "Quick add" : label, calories: kcal, source: .quick,
                                 timestamp: .logTimestamp(for: logDay)))
        dismiss()
    }
}
