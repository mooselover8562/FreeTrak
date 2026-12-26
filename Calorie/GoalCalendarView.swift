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
    var fill: Color { self == .hit ? Cartoon.metBlue : Cartoon.missedGray }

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
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0
    @Environment(\.dismiss) private var dismiss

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
        let palette = CartoonTheme(index: themeIndex).palette
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 4) {
                    arrow("chevron.left", label: scope == .month ? "Previous Month" : "Previous Year", by: -1)
                    CartoonTitle(text: scope == .month ? month.formatted(.dateTime.month(.wide)) : year.formatted(.dateTime.year()))
                    arrow("chevron.right", label: scope == .month ? "Next Month" : "Next Year", by: 1)
                        .disabled(atLatest)
                        .opacity(atLatest ? 0.35 : 1)
                }

                SegmentedPicker(title: "View", selection: $scope, options: Scope.allCases.map { ($0, $0.rawValue) })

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
                    .foregroundStyle(palette.header)
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .cartoonScreen(scope == .month ? month.formatted(.dateTime.year()) : "Calendar", palette: palette, onClose: { dismiss() })
        .simultaneousGesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                if value.translation.width < -50, !atLatest { shift(1) }
                if value.translation.width > 50 { shift(-1) }
            }
        )
        .onChange(of: scope) {
            // Keep month and year in step when switching views.
            if scope == .year, let start = calendar.dateInterval(of: .year, for: month)?.start { year = start }
        }
    }

    private func arrow(_ symbol: String, label: String, by amount: Int) -> some View {
        Button { shift(amount) } label: { CartoonBadge(symbol: symbol, fill: Cartoon.cream, size: 44) }
            .buttonStyle(.cartoonPress)
            .accessibilityLabel(label)
    }

    private func shift(_ amount: Int) {
        Haptics.tick()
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
                        .font(Cartoon.display(15, relativeTo: .caption))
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
                .font(Cartoon.display(18))
                .kerning(0.3)
                .frame(maxWidth: .infinity)
        }
        .padding(16)
        .cartoonCard(radius: 20)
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
            Circle()
                .fill(isFuture ? .clear : status.fill)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if isFuture {
                        Circle().strokeBorder(Cartoon.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    } else {
                        // The chosen day gets a pale ring, and today a heavier outline.
                        if isSelected { Circle().strokeBorder(Cartoon.white, lineWidth: 6) }
                        Circle().strokeBorder(Cartoon.ink, lineWidth: isToday ? 4 : 2.5)
                    }
                }
                .overlay {
                    Text(day.formatted(.dateTime.day()))
                        .font(Cartoon.display(17))
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(status == .hit ? Cartoon.white : Cartoon.ink.opacity(isFuture ? 0.45 : 1))
                }
                .contentShape(.circle)
        }
        .buttonStyle(.cartoonPress)
        .disabled(isFuture)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(calories > 0 ? "\(calories) calories, \(status.description)" : status.description)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
                    .buttonStyle(.cartoonPress)
                    .disabled(month > today)
                }
            }

            Text(targetSummary(days: allDays, today: today, firstLogged: totals.keys.min(), status: status))
                .font(Cartoon.display(18))
                .kerning(0.3)
                .frame(maxWidth: .infinity)
        }
        .padding(16)
        .cartoonCard(radius: 20)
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
                .font(Cartoon.display(16, relativeTo: .caption))
                .underline(isCurrent)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(day.map { $0 > today ? Cartoon.ink.opacity(0.1) : status($0).fill } ?? .clear)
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
        .font(Cartoon.display(16, relativeTo: .caption))
        .frame(maxWidth: .infinity)
    }

    private func item(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .strokeBorder(Cartoon.ink, lineWidth: 2)
                .frame(width: 16, height: 16)
            Text(label)
        }
    }
}
