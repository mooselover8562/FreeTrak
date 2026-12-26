//
//  EditEntryView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Change a logged entry's details or time, or delete it.
struct EditEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let entry: FoodEntry

    @State private var draft: DraftEntry
    @State private var timestamp: Date
    @State private var confirmDelete = false

    init(entry: FoodEntry) {
        self.entry = entry
        _draft = State(initialValue: DraftEntry(entry))
        _timestamp = State(initialValue: entry.timestamp)
    }

    private var isValid: Bool {
        draft.calories > 0 && !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                EntryFormSections(draft: $draft)

                Section {
                    DatePicker("Time", selection: $timestamp, in: ...Date.now)
                }

                Section {
                    Button("Delete Entry", role: .destructive) { confirmDelete = true }
                        .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!isValid)
                }
            }
            .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    context.delete(entry)
                    dismiss()
                }
            }
        }
    }

    private func save() {
        entry.name = draft.name.trimmingCharacters(in: .whitespaces)
        entry.calories = draft.calories
        entry.protein = draft.protein
        entry.carbs = draft.carbs
        entry.fat = draft.fat
        entry.timestamp = timestamp
        dismiss()
    }
}
