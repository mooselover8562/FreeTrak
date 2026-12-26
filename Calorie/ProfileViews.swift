//
//  ProfileViews.swift
//  Calorie
//
//  Form sections for body stats and goals, shared by onboarding and Settings.
//

import SwiftUI

private let poundsPerKg = 2.20462

/// Sex, age, units, height and weight.
struct ProfileFields: View {
    private var profile = StoredProfile()

    var body: some View {
        Section {
            Picker("Sex", selection: profile.$sexRaw) {
                ForEach(Sex.allCases) { Text($0.label).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Sex")
        } footer: {
            Text("Only used to estimate your metabolism.")
        }

        Section("Body") {
            Picker("Units", selection: profile.$usesMetric) {
                Text("Metric").tag(true)
                Text("Imperial").tag(false)
            }
            .pickerStyle(.segmented)

            Picker("Age", selection: profile.$age) {
                ForEach(13...100, id: \.self) { Text("\($0)").tag($0) }
            }

            if profile.usesMetric {
                Picker("Height", selection: heightCentimeters) {
                    ForEach(120...230, id: \.self) { Text("\($0) cm").tag($0) }
                }
            } else {
                Picker("Height", selection: heightInches) {
                    ForEach(48...90, id: \.self) { Text("\($0 / 12)′ \($0 % 12)″").tag($0) }
                }
            }

            LabeledContent("Weight") {
                HStack(spacing: 4) {
                    TextField("Weight", value: weight, format: .number.precision(.fractionLength(0...1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 100)
                    Text(profile.usesMetric ? "kg" : "lb")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var heightCentimeters: Binding<Int> {
        Binding { Int(profile.heightCm.rounded()) } set: { profile.heightCm = Double($0) }
    }

    private var heightInches: Binding<Int> {
        Binding { Int((profile.heightCm / 2.54).rounded()) } set: { profile.heightCm = Double($0) * 2.54 }
    }

    private var weight: Binding<Double> {
        Binding {
            let value = profile.usesMetric ? profile.weightKg : profile.weightKg * poundsPerKg
            return (value * 10).rounded() / 10
        } set: {
            profile.weightKg = profile.usesMetric ? $0 : $0 / poundsPerKg
        }
    }
}

/// Lose, maintain or gain, and how fast.
struct WeightGoalFields: View {
    private var profile = StoredProfile()

    private var rates: [WeeklyRate] { profile.goal.rates(metric: profile.usesMetric) }

    var body: some View {
        Section("I want to") {
            Picker("Goal", selection: profile.$goalRaw) {
                ForEach(WeightGoal.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .onAppear(perform: snapRate)
        .onChange(of: profile.goalRaw) { snapRate() }
        .onChange(of: profile.usesMetric) { snapRate() }

        if profile.goal != .maintain {
            Section {
                ForEach(rates) { rate in
                    Button {
                        profile.weeklyRateKg = rate.kg
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rate.label).foregroundStyle(Color.primary)
                                Text(rate.note).font(.footnote).foregroundStyle(Color.secondary)
                            }
                            Spacer()
                            if isSelected(rate) {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(isSelected(rate) ? .isSelected : [])
                }
            } header: {
                Text(profile.goal == .lose ? "How fast do you want to lose?" : "How fast do you want to gain?")
            } footer: {
                Text(paceFooter)
            }
        }
    }

    private func isSelected(_ rate: WeeklyRate) -> Bool {
        abs(rate.kg - profile.weeklyRateKg) < 0.01
    }

    /// Keep the stored pace on one of the options shown for this goal and unit system.
    private func snapRate() {
        guard profile.goal != .maintain, !rates.contains(where: isSelected) else { return }
        profile.weeklyRateKg = profile.goal.defaultRateKg(metric: profile.usesMetric)
    }

    private var paceFooter: String {
        let plan = profile.plan
        let kcal = abs(plan.adjustment)
        var text = profile.goal == .lose
            ? "About \(kcal) kcal a day less than you burn."
            : "About \(kcal) kcal a day more than you burn."
        if plan.isCapped {
            text += " That pace would put you under \(plan.minimum) kcal a day, so your goal is capped there."
        }
        return text
    }
}

/// How active the user is day to day.
struct ActivityFields: View {
    private var profile = StoredProfile()

    var body: some View {
        Section("Activity Level") {
            ForEach(ActivityLevel.allCases) { level in
                Button {
                    profile.activityRaw = level.rawValue
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(level.title).foregroundStyle(Color.primary)
                            Text(level.detail).font(.footnote).foregroundStyle(Color.secondary)
                        }
                        Spacer()
                        if level == profile.activity {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(level == profile.activity ? .isSelected : [])
            }
        }
    }
}

/// Goal, pace and activity together, for recalculating in Settings.
struct ActivityGoalFields: View {
    var body: some View {
        WeightGoalFields()
        ActivityFields()
    }
}

/// How the recommended target was calculated.
struct PlanBreakdownSection: View {
    let plan: CaloriePlan
    @State private var showSources = false

    var body: some View {
        Section {
            LabeledContent("Resting metabolism", value: "\(Int(plan.bmr.rounded())) kcal")
            LabeledContent("With your activity", value: "\(Int(plan.tdee.rounded())) kcal")
            LabeledContent("Goal adjustment", value: plan.adjustment == 0 ? "None" : "\(plan.adjustment > 0 ? "+" : "")\(plan.adjustment) kcal")
            Button {
                showSources = true
            } label: {
                Label("Sources and Method", systemImage: "book")
            }
            .sheet(isPresented: $showSources) {
                NavigationStack { SourcesView(showsDoneButton: true) }
            }
        } header: {
            Text("How We Calculated This")
        } footer: {
            Text("An estimate from the Mifflin-St Jeor equation, not medical advice. Adjust it as you learn what works for you.")
        }
    }
}

/// Settings screen for recalculating the goal from updated body stats.
struct GoalCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ProfileKey.calorieGoal) private var calorieGoal = 2000
    private var profile = StoredProfile()

    var body: some View {
        Form {
            ProfileFields()
            ActivityGoalFields()
            PlanBreakdownSection(plan: profile.plan)
            Section {
                Button("Use \(profile.plan.target) kcal per Day") {
                    calorieGoal = profile.plan.target
                    dismiss()
                }
                .disabled(!profile.isValid)
            }
        }
        .navigationTitle("Calculate Goal")
        .navigationBarTitleDisplayMode(.inline)
    }
}
