//
//  CleanDayLog.swift
//  Calorie
//
//  The front screen: calories and nutrients left, with the day's meals below them.
//

import SwiftUI
import SwiftData

struct CleanDayLog: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var entries: [FoodEntry]
    @Query private var favorites: [SavedFood]
    @AppStorage("calorieGoal") private var goal = 2000
    @AppStorage(ProfileKey.weightKg) private var weightKg = 70.0
    // Read so the setup card disappears as soon as a provider is chosen.
    @AppStorage(AIProvider.selectionKey) private var providerRaw = AIProvider.gemini.rawValue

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
    /// Meals where the amount is unknown count as zero.
    private func total(_ keyPath: KeyPath<FoodEntry, Double?>) -> Double {
        entries.reduce(0) { $0 + ($1[keyPath: keyPath] ?? 0) }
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
                        .padding(.bottom, Clean.gap)
                    nutrients
                        .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.15), value: totalCalories)
                        .padding(.bottom, Clean.gap)
                    if AIProvider.current.apiKey == nil { setupCard }
                    meals
                    // Room for the tab bar.
                    Color.clear
                        .frame(height: CleanTabBar.height + CleanTabBar.bottomPadding + 24)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, Clean.margin)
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
            .background { Clean.body.ignoresSafeArea() }
            // Keeps meals from showing behind the clock.
            .overlay(alignment: .top) {
                Clean.body.frame(height: top).ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .foregroundStyle(Clean.ink)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: - Header

    private var header: some View {
        ZStack {
            Text(day, format: isToday ? .dateTime.weekday(.wide).month(.abbreviated).day()
                                      : .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                .font(.system(.title3, weight: .semibold))
                .foregroundStyle(Clean.ink)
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
                            .font(.system(.subheadline, weight: .medium))
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .cleanCard(radius: 17)
                    }
                    .buttonStyle(.cleanPress)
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
            CleanBadge(symbol: symbol, fill: Clean.panel, size: 46)
        }
        .buttonStyle(.cleanPress)
        .accessibilityLabel(title)
    }

    // MARK: - Nutrients

    private var nutrients: some View {
        let goals = MacroGoals.recommended(calories: goal, weightKg: weightKg)
        return Grid(horizontalSpacing: 18, verticalSpacing: 15) {
            GridRow {
                NutrientCell(name: "Protein", eaten: total(\.protein), target: goals.protein, color: Clean.protein)
                NutrientCell(name: "Carbs", eaten: total(\.carbs), target: goals.carbs, color: Clean.carbs)
                NutrientCell(name: "Fat", eaten: total(\.fat), target: goals.fat, color: Clean.fat)
            }
            GridRow {
                NutrientCell(name: "Fiber", eaten: total(\.fiber), target: NutrientTargets.fiber(calories: goal),
                             color: Clean.fiber, kind: .minimum)
                NutrientCell(name: "Sugar", eaten: total(\.sugar), target: NutrientTargets.sugar,
                             color: Clean.sugar, kind: .limit)
                NutrientCell(name: "Sodium", eaten: total(\.sodium), target: NutrientTargets.sodium,
                             color: Clean.sodium, unit: "mg", kind: .limit)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 19)
        .cleanCard()
    }

    // MARK: - Meals

    private var setupCard: some View {
        Button { open(.settings) } label: {
            HStack(spacing: 12) {
                CleanBadge(symbol: "camera.fill").accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Turn on photo logging").font(.system(.body, weight: .semibold))
                    Text("Log a meal from a photo or a quick description. Setup takes about a minute.")
                        .font(Clean.finePrint)
                        .foregroundStyle(Clean.dim)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .cleanCard()
            .contentShape(.rect)
        }
        .buttonStyle(.cleanPress)
        .padding(.bottom, Clean.gap)
    }

    /// One card made of separate rows, so each meal can still be swiped.
    @ViewBuilder
    private var meals: some View {
        HStack {
            Text("Meals").accessibilityAddTraits(.isHeader)
            Spacer()
            if !entries.isEmpty { Text("kcal").foregroundStyle(Clean.dim).accessibilityHidden(true) }
        }
        .font(.system(.subheadline, weight: .medium))
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 9)
        .background { CardSlice(isTop: true) }

        if entries.isEmpty {
            Text(isToday ? "Nothing logged yet. Tap + to add food." : "Nothing logged on this day.")
                .font(.system(.callout, weight: .semibold))
                .foregroundStyle(Clean.dim)
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { CardSlice(isBottom: true) }
        }
        ForEach(entries) { entry in
            let isFavorite = Favorites.contains(entry.template, in: favorites)
            Button { open(.edit(entry)) } label: { mealRow(entry, isFavorite: isFavorite) }
                .buttonStyle(.cleanPress)
                .overlay(alignment: .top) { RowDivider().padding(.horizontal, 20) }
                .padding(.bottom, entry.id == entries.last?.id ? 5 : 0)
                .background { CardSlice(isBottom: entry.id == entries.last?.id) }
                // On the leading side only: swiping the other way slides to the Weight page.
                .swipeActions(edge: .leading) {
                    Button(isFavorite ? "Unfavorite" : "Favorite", systemImage: isFavorite ? "star.slash" : "star.fill") {
                        Favorites.toggle(entry.template, in: favorites, context: context)
                    }
                    .tint(Clean.dim)
                    Button("Delete", systemImage: "trash", role: .destructive) { delete(entry) }
                        .tint(Clean.alert)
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
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.name)
                        .font(.system(.callout, weight: .semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Clean.dim)
                            .accessibilityLabel("Favorite")
                    }
                }
                HStack(spacing: 11) {
                    Text(entry.timestamp, format: .dateTime.hour().minute()).foregroundStyle(Clean.dim)
                    // Quick adds have no macros to show.
                    if entry.protein + entry.carbs + entry.fat > 0 {
                        macroDot(entry.protein, "protein", Clean.protein)
                        macroDot(entry.carbs, "carbs", Clean.carbs)
                        macroDot(entry.fat, "fat", Clean.fat)
                    }
                }
                .font(.system(.footnote, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            Text(entry.calories.formatted())
                .font(.system(.title3, weight: .bold))
                .fixedSize()
                .accessibilityLabel("\(entry.calories) calories")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 7)
        .frame(minHeight: 53)
        .contentShape(.rect)
    }

    private func macroDot(_ grams: Double, _ name: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("\(Int(grams.rounded()))g")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int(grams.rounded())) grams \(name)")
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

/// Calories left as a big number over dots that empty through the day.
struct CaloriesCard: View {
    let eaten: Int
    let goal: Int

    var body: some View {
        let left = goal - eaten
        let isOver = left < 0
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(isOver ? "Calories over" : "Calories left").foregroundStyle(isOver ? Clean.alert : Clean.ink)
                Spacer()
                Text("Goal \(goal.formatted())").foregroundStyle(Clean.dim)
            }
            .font(.system(.subheadline, weight: .medium))
            Text(abs(left).formatted())
                .font(.system(size: 66, weight: .bold))
                .tracking(-2.5)
                .foregroundStyle(isOver ? Clean.alert : Clean.ink)
                .contentTransition(.numericText(value: Double(left)))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: 74)
                .padding(.leading, -3)
            DotGauge(used: goal > 0 ? Double(eaten) / Double(goal) : 0)
                .padding(.top, 10)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 19)
        .cleanCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(abs(left).formatted()) calories \(isOver ? "over" : "left of") \(goal.formatted())")
    }
}

/// One nutrient: how much is left, over a bar that fills as it's eaten.
private struct NutrientCell: View {
    enum Kind { case target, minimum, limit }

    let name: String
    let eaten: Double
    let target: Double
    let color: Color
    var unit = "g"
    var kind = Kind.target

    var body: some View {
        let left = Int(target.rounded()) - Int(eaten.rounded())
        // Going past a minimum is good, so it never turns red.
        let isAlert = left < 0 && kind != .minimum
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.system(.subheadline, weight: .medium))
            // One piece of text, so a long amount shrinks evenly.
            Text("\(Text(abs(left).formatted()).font(.system(.title2, weight: .bold))) \(Text(unit + (left >= 0 ? " left" : " over")).font(.system(.footnote, weight: .medium)).foregroundStyle(isAlert ? Clean.alert : Clean.dim))")
                .contentTransition(.numericText(value: Double(left)))
                .frame(height: 30)
                .padding(.bottom, 5)
            NutrientBar(used: target > 0 ? eaten / target : 0, color: isAlert && kind == .limit ? Clean.alert : color)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(Int(eaten.rounded())) of \(Int(target.rounded())) \(unit == "mg" ? "milligrams" : "grams")")
    }
}

/// Part of a card that's split across list rows, rounded only at the card's own ends.
private struct CardSlice: View {
    var isTop = false
    var isBottom = false

    var body: some View {
        // Drawn past the open ends then trimmed back, so the shadow runs unbroken from row to row.
        let past: CGFloat = 40
        UnevenRoundedRectangle(topLeadingRadius: isTop ? Clean.radius : 0, bottomLeadingRadius: isBottom ? Clean.radius : 0,
                               bottomTrailingRadius: isBottom ? Clean.radius : 0, topTrailingRadius: isTop ? Clean.radius : 0,
                               style: .continuous)
            .fill(Clean.panel)
            .shadow(color: .black.opacity(0.055), radius: 9, y: 5)
            .padding(.top, isTop ? 0 : -past)
            .padding(.bottom, isBottom ? 0 : -past)
            .mask {
                Rectangle()
                    .padding(.horizontal, -Clean.margin)
                    .padding(.top, isTop ? -past : 0)
                    .padding(.bottom, isBottom ? -past : 0)
            }
    }
}

// MARK: - Tab bar

struct CleanTabBar: View {
    static let height: CGFloat = 58
    static let bottomPadding: CGFloat = 26

    @Binding var tab: AppTab
    let position: PagerPosition
    @Binding var isAddMenuOpen: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let itemWidth: CGFloat = 94

    var body: some View {
        HStack {
            keys
                .padding(5)
                .cleanCard(radius: Self.height / 2)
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
        .padding(.horizontal, Clean.margin)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The highlight slides along with the pages, following the finger. Lettering darkens where it passes.
    private var keys: some View {
        let key = Capsule()
            .frame(width: Self.itemWidth, height: 48)
            .offset(x: position.progress * Self.itemWidth)
            .frame(maxWidth: .infinity, alignment: .leading)
        return HStack(spacing: 0) {
            item("Today", value: .today)
            item("Weight", value: .weight)
        }
        .overlay {
            ZStack {
                key.foregroundStyle(Clean.soft)
                HStack(spacing: 0) {
                    label("Today")
                    label("Weight")
                }
                .foregroundStyle(Clean.ink)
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
            label(title).foregroundStyle(Clean.dim).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }

    private func label(_ title: String) -> some View {
        Text(title).font(.system(.body, weight: .semibold)).frame(width: Self.itemWidth, height: 48)
    }
}

/// Fades the page out behind the tab bar, so panels don't run into it.
struct TabBarFade: View {
    var body: some View {
        LinearGradient(stops: [.init(color: Clean.body.opacity(0), location: 0), .init(color: Clean.body, location: 0.3)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: CleanTabBar.height + CleanTabBar.bottomPadding + 34)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
