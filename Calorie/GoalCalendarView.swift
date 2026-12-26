//
//  GoalCalendarView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// How a logged day compares with the calorie goal.
enum DayGoalStatus {
    case none, under, hit, over

    /// Two colors only: blue when the goal was met, gray for everything else.
    var fill: Color { self == .hit ? Theme.calories : Theme.hairline }

    var description: String {
        switch self {
        case .none: "nothing logged"
        case .under: "under goal"
        case .hit: "hit goal"
        case .over: "over goal"
        }
    }
}

/// Decides whether a day counts as on target, based on whether the user wants to lose, keep or gain weight.
struct GoalRule {
    let calories: Int
    let weightGoal: WeightGoal

    /// When maintaining, "hit" means within 10% of the goal either way.
    static let maintainTolerance = 0.10

    func status(for eaten: Int) -> DayGoalStatus {
        guard eaten > 0, calories > 0 else { return .none }
        switch weightGoal {
        case .lose:
            return eaten <= calories ? .hit : .over
        case .gain:
            return eaten >= calories ? .hit : .under
        case .maintain:
            let ratio = Double(eaten) / Double(calories)
            if ratio < 1 - Self.maintainTolerance { return .under }
            if ratio > 1 + Self.maintainTolerance { return .over }
            return .hit
        }
    }

    /// What counts as meeting the goal, for the legend.
    var metLabel: String {
        switch weightGoal {
        case .lose: "At or under goal"
        case .gain: "At or over goal"
        case .maintain: "Within 10% of goal"
        }
    }
}

/// Calendar where each day is a square filled by whether it hit the calorie goal, like an activity graph.
/// Month view shows one month with day numbers; year view shows all twelve months at a glance.
struct GoalCalendarView: View {
    @Binding var selection: Date
    let today: Date
    var onPick: () -> Void = {}

    private enum Scope: String, CaseIterable { case month = "Month", year = "Year" }

    @State private var scope: Scope = .month
    @State private var month: Date
    @State private var year: Date

    @AppStorage("calorieGoal") private var goal = 2000
    @AppStorage(ProfileKey.goal) private var weightGoalRaw = WeightGoal.maintain.rawValue

    init(selection: Binding<Date>, today: Date, onPick: @escaping () -> Void = {}) {
        _selection = selection
        self.today = today
        self.onPick = onPick
        let cal = Calendar.current
        _month = State(initialValue: cal.dateInterval(of: .month, for: selection.wrappedValue)?.start ?? today)
        _year = State(initialValue: cal.dateInterval(of: .year, for: selection.wrappedValue)?.start ?? today)
    }

    private var calendar: Calendar { .current }
    private var rule: GoalRule {
        GoalRule(calories: goal, weightGoal: WeightGoal(rawValue: weightGoalRaw) ?? .maintain)
    }
    private var atLatest: Bool {
        scope == .month
            ? calendar.isDate(month, equalTo: today, toGranularity: .month)
            : calendar.isDate(year, equalTo: today, toGranularity: .year)
    }

    var body: some View {
        VStack(spacing: 16) {
            Picker("View", selection: $scope) {
                ForEach(Scope.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)

            HStack {
                Text(scope == .month ? month.formatted(.dateTime.month(.wide).year())
                                     : year.formatted(.dateTime.year()))
                    .font(.title3.bold())
                Spacer()
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel(scope == .month ? "Previous Month" : "Previous Year")
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
                    .accessibilityLabel(scope == .month ? "Next Month" : "Next Year")
                    .disabled(atLatest)
                    .padding(.leading, 20)
            }
            .font(.body.weight(.semibold))

            switch scope {
            case .month:
                MonthGrid(month: month, today: today, selection: selection, rule: rule) { day in
                    selection = day
                    onPick()
                }
                .id(month)
            case .year:
                YearGrid(year: year, today: today, rule: rule) { tapped in
                    month = tapped
                    withAnimation(.snappy) { scope = .month }
                }
                .id(year)
            }

            Legend(metLabel: rule.metLabel)
        }
        .padding(.horizontal, 20)
        .gesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                if value.translation.width < -50, !atLatest { shift(1) }
                if value.translation.width > 50 { shift(-1) }
            }
        )
        .onChange(of: scope) {
            // Keep month and year in step when switching views.
            if scope == .year, let start = calendar.dateInterval(of: .year, for: month)?.start { year = start }
        }
    }

    private func shift(_ amount: Int) {
        withAnimation(.snappy) {
            switch scope {
            case .month:
                if let next = calendar.date(byAdding: .month, value: amount, to: month) { month = next }
            case .year:
                if let next = calendar.date(byAdding: .year, value: amount, to: year) { year = next }
            }
        }
    }
}

// MARK: - Shared helpers

private extension Calendar {
    /// Leading blanks so the first day lands under its weekday, then each day of the month.
    func cells(for month: Date) -> [Date?] {
        guard let range = range(of: .day, in: .month, for: month) else { return [] }
        let blanks = (component(.weekday, from: month) - firstWeekday + 7) % 7
        let days = range.compactMap { date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: blanks) + days
    }

    var orderedVeryShortWeekdays: [String] {
        let symbols = veryShortStandaloneWeekdaySymbols
        let first = firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    func dailyTotals(_ entries: [FoodEntry]) -> [Date: Int] {
        entries.reduce(into: [:]) { $0[startOfDay(for: $1.timestamp), default: 0] += $1.calories }
    }
}

/// "17 of 27 days on target". Counting starts at the first logged day, so the months before someone
/// started using the app don't count against them. Today only counts once it's on target.
private func targetSummary(days: [Date], today: Date, firstLogged: Date?, status: (Date) -> DayGoalStatus) -> String {
    guard let firstLogged else { return "Nothing logged yet" }
    let counted = days.filter { $0 >= firstLogged && ($0 < today || ($0 == today && status($0) == .hit)) }
    let hits = counted.filter { status($0) == .hit }.count
    return "\(hits) of \(counted.count) days on target"
}

private func entriesQuery(from start: Date, to end: Date) -> Query<FoodEntry, [FoodEntry]> {
    Query(filter: #Predicate<FoodEntry> { $0.timestamp >= start && $0.timestamp < end })
}

// MARK: - Month

private struct MonthGrid: View {
    let month: Date
    let today: Date
    let selection: Date
    let rule: GoalRule
    let pick: (Date) -> Void

    @Query private var entries: [FoodEntry]

    init(month: Date, today: Date, selection: Date, rule: GoalRule, pick: @escaping (Date) -> Void) {
        self.month = month
        self.today = today
        self.selection = selection
        self.rule = rule
        self.pick = pick
        _entries = entriesQuery(from: month, to: Calendar.current.date(byAdding: .month, value: 1, to: month) ?? month)
    }

    var body: some View {
        let calendar = Calendar.current
        let totals = calendar.dailyTotals(entries)
        let status = { (day: Date) in rule.status(for: totals[day] ?? 0) }
        let cells = calendar.cells(for: month)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        VStack(spacing: 14) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(calendar.orderedVeryShortWeekdays.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        DayCell(day: day, status: status(day), isToday: day == today,
                                isSelected: day == selection, isFuture: day > today,
                                calories: totals[day] ?? 0) { pick(day) }
                    } else {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                    }
                }
            }

            Text(targetSummary(days: cells.compactMap { $0 }, today: today, firstLogged: totals.keys.min(), status: status))
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct DayCell: View {
    let day: Date
    let status: DayGoalStatus
    let isToday: Bool
    let isSelected: Bool
    let isFuture: Bool
    let calories: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isFuture ? Theme.hairline.opacity(0.4) : status.fill)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Text(day.formatted(.dateTime.day()))
                        .font(.subheadline.weight(isToday ? .bold : .medium))
                        .monospacedDigit()
                        .foregroundStyle(textColor)
                }
                .overlay {
                    if isSelected || isToday {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isSelected ? Color.white : Theme.calories, lineWidth: 2)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(calories > 0 ? "\(calories) calories, \(status.description)" : status.description)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var textColor: Color {
        if isFuture { return Color.secondary.opacity(0.5) }
        return status == .hit ? .black : .secondary
    }
}

// MARK: - Year

private struct YearGrid: View {
    let year: Date
    let today: Date
    let rule: GoalRule
    let pickMonth: (Date) -> Void

    @Query private var entries: [FoodEntry]

    init(year: Date, today: Date, rule: GoalRule, pickMonth: @escaping (Date) -> Void) {
        self.year = year
        self.today = today
        self.rule = rule
        self.pickMonth = pickMonth
        _entries = entriesQuery(from: year, to: Calendar.current.date(byAdding: .year, value: 1, to: year) ?? year)
    }

    var body: some View {
        let calendar = Calendar.current
        let totals = calendar.dailyTotals(entries)
        let status = { (day: Date) in rule.status(for: totals[day] ?? 0) }
        let months = (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: year) }
        let allDays = months.flatMap { calendar.cells(for: $0).compactMap { $0 } }

        VStack(spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 16) {
                ForEach(months, id: \.self) { month in
                    Button { pickMonth(month) } label: {
                        MiniMonth(month: month, today: today, status: status)
                    }
                    .buttonStyle(.plain)
                    .disabled(month > today)
                }
            }

            Text(targetSummary(days: allDays, today: today, firstLogged: totals.keys.min(), status: status))
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct MiniMonth: View {
    let month: Date
    let today: Date
    let status: (Date) -> DayGoalStatus

    var body: some View {
        let calendar = Calendar.current
        // Always six rows, so every month in the year grid is the same height and the labels line up.
        let monthCells = calendar.cells(for: month)
        let cells = monthCells + Array(repeating: nil, count: max(0, 42 - monthCells.count))
        let isCurrent = calendar.isDate(month, equalTo: today, toGranularity: .month)
        let days = cells.compactMap { $0 }
        let hits = days.filter { $0 <= today && status($0) == .hit }.count

        VStack(alignment: .leading, spacing: 6) {
            Text(month.formatted(.dateTime.month(.abbreviated)))
                .font(.caption.weight(.semibold))
                .foregroundStyle(isCurrent ? Theme.calories : .primary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(day.map { $0 > today ? Theme.hairline.opacity(0.4) : status($0).fill } ?? .clear)
                        .aspectRatio(1, contentMode: .fit)
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
        .accessibilityValue("\(hits) days on target")
        .accessibilityHint("Shows this month")
    }
}

// MARK: - Legend

private struct Legend: View {
    let metLabel: String

    var body: some View {
        HStack(spacing: 16) {
            item(DayGoalStatus.hit.fill, metLabel)
            item(DayGoalStatus.none.fill, "Missed or no log")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func item(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 12, height: 12)
            Text(label)
        }
    }
}
