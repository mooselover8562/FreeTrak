//
//  ReviewEntryView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Name, calories and macro fields, shared by the review and edit screens. Place inside a Form.
struct EntryFormSections: View {
    @Binding var draft: DraftEntry
    var caloriesFooter: String?

    var body: some View {
        Section("Meal") {
            TextField("Name", text: $draft.name)
        }

        Section {
            LabeledContent("Calories") {
                TextField("kcal", value: $draft.calories, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .font(.system(.title2, weight: .bold))
            }
        } footer: {
            if let caloriesFooter { Text(caloriesFooter) }
        }

        Section("Macros (g)") {
            macroField("Protein", value: $draft.protein)
            macroField("Carbs", value: $draft.carbs)
            macroField("Fat", value: $draft.fat)
        }
    }

    private func macroField(_ title: String, value: Binding<Double>) -> some View {
        LabeledContent(title) {
            TextField("g", value: value, format: .number.precision(.fractionLength(0)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// Editable form for an AI estimate before it's saved. Embed inside a NavigationStack.
struct ReviewEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.logDay) private var logDay
    @State private var draft: DraftEntry
    private let onClose: () -> Void
    private let onSaved: () -> Void

    init(draft: DraftEntry, onClose: @escaping () -> Void, onSaved: @escaping () -> Void) {
        _draft = State(initialValue: draft)
        self.onClose = onClose
        self.onSaved = onSaved
    }

    var body: some View {
        CleanForm(subtitle: "Check the estimate", onClose: onClose) {
            CleanCount(calories: draft.calories, caption: "Calories, about")
                .containerValue(\.isBareRow, true)
            EntryFormSections(draft: $draft,
                              caloriesFooter: "Estimates can be off. Adjust anything that looks wrong.")
        }
        .cleanAction("Add \(draft.calories.formatted()) calories", isDisabled: draft.calories <= 0, savesWork: true) {
            context.insert(FoodEntry(draft, timestamp: .logTimestamp(for: logDay)))
            Haptics.saved()
            onSaved()
        }
    }
}
