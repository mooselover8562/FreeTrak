//
//  RetroDayLog.swift
//  Calorie
//
//  The front screen: calories and macros left, with the day's meals below them.
//

import SwiftUI
import SwiftData

struct RetroDayLog: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var entries: [FoodEntry]
    @Query private var favorites: [SavedFood]
    @AppStorage("calorieGoal") private var goal = 2000
    @AppStorage(ProfileKey.weightKg) private var weightKg = 70.0
    // Read so the setup card disappears as soon as a provider is chosen.
    @AppStorage(AIProvider.selectionKey) private var providerRaw = AIProvider.gemini.rawValue
    @ScaledMetric private var timeWidth: CGFloat = 78

    let day: Date
    let today: Date
    @Binding var activeSheet: ActiveSheet?
    let onShowToday: () -> Void

    init(day: Date, today: Date, activeSheet: Binding<ActiveSheet?>, onShowToday: @escaping () -> Void) {
        self.day = day
        self.today = today
        self.onShowToday = onShowToday
        _activeSheet = activeSheet
        let start = day
        let end = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        _entries = Query(filter: #Predicate<FoodEntry> { $0.timestamp >= start && $0.timestamp < end },
                         sort: \.timestamp, order: .reverse)
    }

    private var isToday: Bool { day == today }
    private var totalCalories: Int { entries.reduce(0) { $0 + $1.calories } }
    private func total(_ keyPath: KeyPath<FoodEntry, Double>) -> Double {
        entries.reduce(0) { $0 + $1[keyPath: keyPath] }
    }

    var body: some View {
        GeometryReader { geometry in
            let top = geometry.safeAreaInsets.top
            List {
                Group {
                    header
                        .padding(.top, top)
                        .padding(.bottom, 14)
                    CaloriesCard(eaten: totalCalories, goal: goal)
                        .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.15), value: totalCalories)
                        .padding(.bottom, Retro.gap)
                    macros
                        .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.15), value: totalCalories)
                        .padding(.bottom, Retro.gap)
                    if AIProvider.current.apiKey == nil { setupCard }
                    meals
                    // Room for the tab bar.
                    Color.clear
                        .frame(height: RetroTabBar.height + RetroTabBar.bottomPadding + 24)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, Retro.margin)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets())
            }
            .listStyle(.plain)
            .listRowSpacing(0)
            .environment(\.defaultMinListRowHeight, 0)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .ignoresSafeArea()
            .background { Retro.body.ignoresSafeArea() }
            // Keeps meals from showing behind the clock.
            .overlay(alignment: .top) {
                Retro.body.frame(height: top).ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .foregroundStyle(Retro.ink)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: - Header

    private var header: some View {
        ZStack {
            Text(day, format: isToday ? .dateTime.weekday(.wide).month(.abbreviated).day()
                                      : .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                .font(Retro.display(19, relativeTo: .title3))
                .foregroundStyle(Retro.print)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, isToday ? 56 : 116)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                headerButton("Calendar", symbol: "calendar") { activeSheet = .calendar }
                Spacer()
                if !isToday {
                    Button {
                        Haptics.light()
                        onShowToday()
                    } label: {
                        Text("Today")
                            .font(Retro.display(15))
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .retroCard(radius: 17)
                    }
                    .buttonStyle(.retroPress)
                }
                headerButton("Settings", symbol: "slider.horizontal.3") { activeSheet = .settings }
            }
        }
        .frame(height: 46)
    }

    private func headerButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            RetroBadge(symbol: symbol, fill: Retro.panel, size: 46)
        }
        .buttonStyle(.retroPress)
        .accessibilityLabel(title)
    }

    // MARK: - Macros

    private var macros: some View {
        let goals = MacroGoals.recommended(calories: goal, weightKg: weightKg)
        return HStack(spacing: Retro.gap) {
            macro("Protein", total(\.protein), goals.protein)
            macro("Carbs", total(\.carbs), goals.carbs)
            macro("Fat", total(\.fat), goals.fat)
        }
    }

    private func macro(_ label: String, _ value: Double, _ goal: Double) -> some View {
        let grams = Int(goal.rounded()) - Int(value.rounded())
        return VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Retro.display(14, relativeTo: .subheadline))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(abs(grams).formatted())
                    .font(Retro.display(28, relativeTo: .title))
                    .contentTransition(.numericText(value: Double(grams)))
                Text(grams >= 0 ? "g left" : "g over")
                    .font(Retro.display(13, relativeTo: .footnote))
                    .foregroundStyle(grams >= 0 ? Retro.dim : Retro.alert)
            }
            DotGauge.macro(used: goal > 0 ? value / goal : 0).padding(.top, 6)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 12)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .retroCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(Int(value.rounded())) of \(Int(goal.rounded())) grams")
    }

    // MARK: - Meals

    private var setupCard: some View {
        Button { open(.settings) } label: {
            HStack(spacing: 12) {
                RetroBadge(symbol: "camera.fill").accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Turn on photo logging").font(Retro.display(17))
                    Text("Log a meal from a photo or a quick description. Setup takes about a minute.")
                        .font(Retro.finePrint)
                        .foregroundStyle(Retro.dim)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .retroCard()
            .contentShape(.rect)
        }
        .buttonStyle(.retroPress)
        .padding(.bottom, Retro.gap)
    }

    /// One card made of separate rows, so each meal can still be swiped.
    @ViewBuilder
    private var meals: some View {
        HStack {
            Text("Meals").accessibilityAddTraits(.isHeader)
            Spacer()
            if !entries.isEmpty { Text("kcal").foregroundStyle(Retro.dim).accessibilityHidden(true) }
        }
        .font(Retro.display(14, relativeTo: .subheadline))
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 9)
        .background { CardSlice(isTop: true) }

        if entries.isEmpty {
            Text(isToday ? "Nothing logged yet. Tap + to add food." : "Nothing logged on this day.")
                .font(Retro.display(16))
                .foregroundStyle(Retro.dim)
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { CardSlice(isBottom: true) }
        }
        ForEach(entries) { entry in
            let isFavorite = Favorites.contains(entry.template, in: favorites)
            Button { open(.edit(entry)) } label: { mealRow(entry, isFavorite: isFavorite) }
                .buttonStyle(.retroPress)
                .overlay(alignment: .top) { RowDivider().padding(.horizontal, 20) }
                .padding(.bottom, entry.id == entries.last?.id ? 5 : 0)
                .background { CardSlice(isBottom: entry.id == entries.last?.id) }
                // On the leading side only: swiping the other way slides to the Weight page.
                .swipeActions(edge: .leading) {
                    Button(isFavorite ? "Unfavorite" : "Favorite", systemImage: isFavorite ? "star.slash" : "star.fill") {
                        Favorites.toggle(entry.template, in: favorites, context: context)
                    }
                    .tint(Retro.dim)
                    Button("Delete", systemImage: "trash", role: .destructive) { delete(entry) }
                        .tint(Retro.red)
                }
                .contextMenu {
                    Button(isToday ? "Log Again" : "Log Again Today", systemImage: "arrow.counterclockwise") {
                        context.insert(entry.template.makeEntry(at: .now))
                        Haptics.saved()
                    }
                    Button(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                           systemImage: isFavorite ? "star.slash" : "star") {
                        Favorites.toggle(entry.template, in: favorites, context: context)
                    }
                    Button("Edit", systemImage: "pencil") { activeSheet = .edit(entry) }
                    Button("Delete", systemImage: "trash", role: .destructive) { delete(entry) }
                }
        }
    }

    private func mealRow(_ entry: FoodEntry, isFavorite: Bool) -> some View {
        HStack(spacing: 0) {
            Text(entry.timestamp, format: .dateTime.hour().minute())
                .font(Retro.display(13, relativeTo: .footnote))
                .foregroundStyle(Retro.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: timeWidth, alignment: .leading)
            Text(entry.name)
                .font(Retro.display(17))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if isFavorite {
                Image(systemName: "star.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Retro.dim)
                    .padding(.leading, 6)
                    .accessibilityLabel("Favorite")
            }
            Spacer(minLength: 10)
            Text(entry.calories.formatted())
                .font(Retro.display(18))
                .fixedSize()
                .accessibilityLabel("\(entry.calories) calories")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .frame(minHeight: 44)
        .contentShape(.rect)
    }

    private func open(_ sheet: ActiveSheet) {
        Haptics.light()
        activeSheet = sheet
    }

    private func delete(_ entry: FoodEntry) {
        context.delete(entry)
        Haptics.removed()
    }
}

/// Calories left as a number over a field of dots. Each dot is a hundredth of the goal.
struct CaloriesCard: View {
    let eaten: Int
    let goal: Int

    var body: some View {
        let left = goal - eaten
        let isOver = left < 0
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(isOver ? "Calories over" : "Calories left").foregroundStyle(isOver ? Retro.alert : Retro.ink)
                Spacer()
                Text("Goal \(goal.formatted())").foregroundStyle(Retro.dim)
            }
            .font(Retro.display(14, relativeTo: .subheadline))
            Text(abs(left).formatted())
                .font(.custom("Futura-Medium", fixedSize: 72))
                .tracking(-2)
                .foregroundStyle(isOver ? Retro.alert : Retro.number)
                .contentTransition(.numericText(value: Double(left)))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: 74)
                .padding(.leading, -3)
            DotGauge(used: goal > 0 ? Double(eaten) / Double(goal) : 0)
                .padding(.top, 9)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .retroCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(abs(left).formatted()) calories \(isOver ? "over" : "left of") \(goal.formatted())")
    }
}

/// Part of a card that's split across list rows, rounded only at the card's own ends.
private struct CardSlice: View {
    var isTop = false
    var isBottom = false

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: isTop ? Retro.radius : 0, bottomLeadingRadius: isBottom ? Retro.radius : 0,
                               bottomTrailingRadius: isBottom ? Retro.radius : 0, topTrailingRadius: isTop ? Retro.radius : 0,
                               style: .continuous)
            .fill(Retro.panel)
    }
}

// MARK: - Tab bar

struct RetroTabBar: View {
    static let height: CGFloat = 58
    static let bottomPadding: CGFloat = 26

    @Binding var tab: AppTab
    let position: PagerPosition
    @Binding var isAddMenuOpen: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let itemWidth: CGFloat = 98

    var body: some View {
        HStack {
            keys
                .padding(5)
                .retroCard(radius: 16)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isTabBar)
            Spacer()
            Group {
                if tab == .today {
                    AddFoodButton(isOpen: $isAddMenuOpen)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: tab)
        }
        .frame(height: Self.height)
        .padding(.horizontal, Retro.margin)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The red key slides along with the pages, following the finger. Lettering turns white where it passes.
    private var keys: some View {
        let key = RoundedRectangle(cornerRadius: 12, style: .continuous)
            .frame(width: Self.itemWidth, height: 48)
            .offset(x: position.progress * Self.itemWidth)
            .frame(maxWidth: .infinity, alignment: .leading)
        return HStack(spacing: 0) {
            item("Today", value: .today)
            item("Weight", value: .weight)
        }
        .overlay {
            ZStack {
                key.foregroundStyle(Retro.red)
                HStack(spacing: 0) {
                    label("Today")
                    label("Weight")
                }
                .foregroundStyle(Retro.white)
                .mask { key }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func item(_ title: String, value: AppTab) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.35)) {
                tab = value
                isAddMenuOpen = false
            }
        } label: {
            label(title).foregroundStyle(Retro.ink).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }

    private func label(_ title: String) -> some View {
        Text(title).font(Retro.display(17)).frame(width: Self.itemWidth, height: 48)
    }
}

/// Fades the page out behind the tab bar, so panels don't run into it.
struct TabBarFade: View {
    var body: some View {
        LinearGradient(stops: [.init(color: Retro.body.opacity(0), location: 0), .init(color: Retro.body, location: 0.3)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: RetroTabBar.height + RetroTabBar.bottomPadding + 34)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
