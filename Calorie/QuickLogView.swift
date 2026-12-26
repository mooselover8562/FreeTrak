//
//  QuickLogView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Ring up a calorie number on a cash register, hit Add.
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
            CartoonForm(subtitle: "Quick add", onClose: { dismiss() }) {
                VStack(spacing: 0) {
                    digits
                    register
                }
                .padding(.horizontal, 12)
                .containerValue(\.isBareRow, true)
            }
            .cartoonAction(kcal.map { "Add \($0.formatted()) calories" } ?? "Add calories", isDisabled: kcal == nil, savesWork: true, action: add)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: keyTaps)
        }
    }

    /// Flags that pop up out of the register, one for each digit.
    private var digits: some View {
        HStack(spacing: 6) {
            ForEach(Array((calories.isEmpty ? "0" : calories).enumerated()), id: \.offset) { _, digit in
                VStack(spacing: 0) {
                    Text(String(digit))
                        .font(.custom("Ranchers-Regular", fixedSize: 58))
                        .foregroundStyle(calories.isEmpty ? Cartoon.ink.opacity(0.3) : Cartoon.red)
                        .frame(width: 56, height: 74)
                        .background {
                            RoundedRectangle(cornerRadius: 6).fill(Cartoon.white)
                            RoundedRectangle(cornerRadius: 6).strokeBorder(Cartoon.ink, lineWidth: 3)
                        }
                    Cartoon.ink.frame(width: 5, height: 16)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kcal ?? 0) calories")
    }

    private var register: some View {
        VStack(spacing: 0) {
            RegisterTop()
                .fill(Cartoon.mustard)
                .stroke(Cartoon.ink, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
                .frame(height: 26)
                .padding(.horizontal, 2)
            VStack(spacing: 14) {
                TextField("Label (optional)", text: $name)
                    .submitLabel(.done)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background {
                        RoundedRectangle(cornerRadius: 8).fill(Cartoon.cream)
                        RoundedRectangle(cornerRadius: 8).strokeBorder(Cartoon.ink, lineWidth: 3)
                    }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                    ForEach(Self.keys, id: \.self) { key in
                        Button { press(key) } label: {
                            Group {
                                if key == "⌫" {
                                    Image(systemName: "delete.left.fill").font(.system(size: 21, weight: .bold))
                                } else {
                                    Text(key).font(.custom("Ranchers-Regular", fixedSize: 28))
                                }
                            }
                            .foregroundStyle(Cartoon.ink)
                            .frame(width: 60, height: 56)
                            .cartoonCard(fill: key == "⌫" || key == "C" ? Cartoon.mustard : Cartoon.white, radius: 28)
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.cartoonPress)
                        .accessibilityLabel(key == "⌫" ? "Delete" : key == "C" ? "Clear" : key)
                    }
                }
            }
            .padding(18)
            .cartoonCard(fill: Cartoon.red, radius: 14)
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

private struct RegisterTop: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 18, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 18, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY + 4))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY + 4))
        path.closeSubpath()
        return path
    }
}
