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
    @State private var keyTaps = 0

    private static let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "⌫"]

    private var kcal: Int? {
        guard let value = Int(calories), value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            RetroForm(subtitle: "Quick add", onClose: { dismiss() }) {
                RetroCount(calories: kcal ?? 0)
                    .containerValue(\.isBareRow, true)
                Section { TextField("Label (optional)", text: $name).submitLabel(.done) }
                keypad
                    .containerValue(\.isBareRow, true)
            }
            .retroAction(kcal.map { "Add \($0.formatted()) calories" } ?? "Add calories", isDisabled: kcal == nil, savesWork: true, action: add)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: keyTaps)
        }
    }

    private var keypad: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Retro.gap), count: 3), spacing: Retro.gap) {
            ForEach(Self.keys, id: \.self) { key in
                Button { press(key) } label: {
                    Group {
                        if key == "⌫" {
                            Image(systemName: "delete.left").font(.system(size: 20, weight: .semibold))
                        } else {
                            Text(key).font(.custom("Futura-Medium", fixedSize: 25))
                        }
                    }
                    .foregroundStyle(Retro.ink)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .retroCard(fill: key == "⌫" || key == "C" ? Retro.soft : Retro.panel, radius: 16)
                    .contentShape(.rect)
                }
                .buttonStyle(.retroPress)
                .accessibilityLabel(key == "⌫" ? "Delete" : key == "C" ? "Clear" : key)
            }
        }
    }

    private func press(_ key: String) {
        keyTaps += 1
        withAnimation(.snappy(duration: 0.2)) {
            switch key {
            case "C": calories = ""
            case "⌫": calories = String(calories.dropLast())
            // Four digits is plenty, and a number can't start with zero.
            default: if calories.count < 4, !(calories.isEmpty && key == "0") { calories += key }
            }
        }
    }

    private func add() {
        guard let kcal else { return }
        let label = name.trimmingCharacters(in: .whitespaces)
        context.insert(FoodEntry(name: label.isEmpty ? "Quick add" : label, calories: kcal, source: .quick,
                                 timestamp: .logTimestamp(for: logDay)))
        Haptics.saved()
        dismiss()
    }
}
