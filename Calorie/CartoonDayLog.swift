//
//  CartoonDayLog.swift
//  Calorie
//
//  The front screen: a picture of what's left today, with the day's meals below it.
//

import SwiftUI
import SwiftData

/// Where the hill meets the picture, kept apart so scrolling only redraws the hill.
@Observable
private final class HillPosition {
    var y: CGFloat = 600
}

struct CartoonDayLog: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var entries: [FoodEntry]
    @Query private var favorites: [SavedFood]
    @AppStorage("calorieGoal") private var goal = 2000
    @AppStorage(ProfileKey.weightKg) private var weightKg = 70.0
    // Read so the setup card disappears as soon as a provider is chosen.
    @AppStorage(AIProvider.selectionKey) private var providerRaw = AIProvider.gemini.rawValue
    @State private var hill = HillPosition()

    let day: Date
    let today: Date
    let theme: CartoonTheme
    @Binding var activeSheet: ActiveSheet?
    let onShowToday: () -> Void

    /// How much of the Meals section shows above the tab bar before scrolling.
    private static let mealsPeek: CGFloat = 60

    init(day: Date, today: Date, theme: CartoonTheme, activeSheet: Binding<ActiveSheet?>, onShowToday: @escaping () -> Void) {
        self.day = day
        self.today = today
        self.theme = theme
        self.onShowToday = onShowToday
        _activeSheet = activeSheet
        let start = day
        let end = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        _entries = Query(filter: #Predicate<FoodEntry> { $0.timestamp >= start && $0.timestamp < end },
                         sort: \.timestamp, order: .reverse)
    }

    private var palette: CartoonTheme.Palette { theme.palette }
    private var isToday: Bool { day == today }
    private var totalCalories: Int { entries.reduce(0) { $0 + $1.calories } }
    private func total(_ keyPath: KeyPath<FoodEntry, Double>) -> Double {
        entries.reduce(0) { $0 + $1[keyPath: keyPath] }
    }
    private var remaining: Int { goal - totalCalories }

    var body: some View {
        GeometryReader { geometry in
            let top = geometry.safeAreaInsets.top
            let height = geometry.size.height + top + geometry.safeAreaInsets.bottom
            List {
                Group {
                    front
                        .padding(.top, top)
                        // Leaves the Meals heading showing above the tab bar. Short screens,
                        // such as landscape, scroll instead of squashing the picture.
                        .frame(minHeight: max(height - CartoonTabBar.height - CartoonTabBar.bottomPadding - Self.mealsPeek, 500))
                    meals
                    // Room for the tab bar.
                    Color.clear
                        .frame(height: CartoonTabBar.height + CartoonTabBar.bottomPadding + 6)
                        .accessibilityHidden(true)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets())
            }
            .listStyle(.plain)
            .listRowSpacing(12)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .ignoresSafeArea()
            .background { Backdrop(theme: theme, hill: hill) }
            .overlay(alignment: .top) { ClockShade(color: palette.ground, hill: hill, height: top) }
        }
        .foregroundStyle(Cartoon.ink)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: - Picture

    private var front: some View {
        let isOver = remaining < 0
        let left = goal > 0 ? Double(remaining) / Double(goal) : 0
        return VStack(spacing: 0) {
            header
            VStack(spacing: -7) {
                InkNumber(text: abs(remaining).formatted(), color: isOver ? Cartoon.red : palette.number)
                    .frame(height: 110)
                Text(isOver ? "Calories over!" : "Calories left!")
                    .font(Cartoon.display(20, relativeTo: .title3))
                    .kerning(1)
                    .foregroundStyle(isOver ? Cartoon.white : Cartoon.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .background {
                        RoundedRectangle(cornerRadius: 6).fill(isOver ? Cartoon.red : Cartoon.cream)
                        RoundedRectangle(cornerRadius: 6).strokeBorder(Cartoon.ink, lineWidth: 3)
                    }
                    .rotationEffect(.degrees(-2))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(abs(remaining).formatted()) calories \(isOver ? "over" : "left of") \(goal.formatted())")

            CartoonArt(theme: theme, left: left)
                .animation(reduceMotion ? nil : .spring(duration: 0.9), value: left)
                .frame(minHeight: 160, maxHeight: .infinity)
                .padding(.top, 4)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { hill.y = $0 }
                .accessibilityHidden(true)

            macros
                .padding(.horizontal, 24)
                .padding(.top, 14)
        }
    }

    private var header: some View {
        ZStack {
            Text(day, format: isToday ? .dateTime.weekday(.wide).month(.abbreviated).day()
                                      : .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                .font(Cartoon.script(25, bold: true, relativeTo: .title2))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, isToday ? 52 : 112)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                headerButton("Calendar", symbol: "calendar") { activeSheet = .calendar }
                Spacer()
                if !isToday {
                    Button {
                        Haptics.light()
                        onShowToday()
                    } label: {
                        Text("Today")
                            .font(Cartoon.display(16))
                            .foregroundStyle(Cartoon.ink)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background {
                                Capsule().fill(Cartoon.cream)
                                Capsule().strokeBorder(Cartoon.ink, lineWidth: 2.5)
                            }
                    }
                    .buttonStyle(.cartoonPress)
                }
                headerButton("Settings", symbol: "slider.horizontal.3") { activeSheet = .settings }
            }
        }
        .foregroundStyle(palette.header)
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func headerButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .bold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.cartoonPress)
        .accessibilityLabel(title)
    }

    // MARK: - Macros

    private var macros: some View {
        let goals = MacroGoals.recommended(calories: goal, weightKg: weightKg)
        return HStack(alignment: .top, spacing: 22) {
            macro("Protein", .drumstick, total(\.protein), goals.protein)
            macro("Carbs", .toast, total(\.carbs), goals.carbs)
            macro("Fat", .butter, total(\.fat), goals.fat)
        }
    }

    private func macro(_ label: String, _ kind: MacroCharacter.Kind, _ value: Double, _ goal: Double) -> some View {
        let share = goal > 0 ? min(max(value / goal, 0), 1) : 0
        let grams = Int(goal.rounded()) - Int(value.rounded())
        return VStack(spacing: 0) {
            MacroCharacter(kind: kind)
                .frame(width: 60, height: 60)
            Capsule()
                .fill(Cartoon.cream)
                .overlay(alignment: .leading) {
                    GeometryReader { bar in
                        Rectangle()
                            .fill(palette.accent)
                            .overlay(alignment: .trailing) {
                                if share > 0.02 && share < 1 { Cartoon.ink.frame(width: 3) }
                            }
                            .frame(width: bar.size.width * share)
                    }
                }
                .clipShape(.capsule)
                .overlay { Capsule().strokeBorder(Cartoon.ink, lineWidth: 3) }
                .frame(height: 14)
                .padding(.top, 6)
            Text(label)
                .font(Cartoon.display(18))
                .kerning(0.4)
                .padding(.top, 4)
            Text(grams >= 0 ? "\(grams) g left" : "\(-grams) g over")
                .font(Cartoon.script(16, relativeTo: .subheadline))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(Int(value.rounded())) of \(Int(goal.rounded())) grams")
    }

    // MARK: - Meals

    @ViewBuilder
    private var meals: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Meals")
                .font(Cartoon.display(28, relativeTo: .title))
                .kerning(0.6)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Recents") { open(.recents) }
                .font(Cartoon.script(20))
                .buttonStyle(.cartoonPress)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 26)

        if AIProvider.current.apiKey == nil {
            Button { open(.settings) } label: {
                mealCard(symbol: "camera.viewfinder", title: "Turn on photo logging",
                         detail: "Log a meal from a photo or a quick description. Setup takes about a minute.",
                         fill: palette.tab)
            }
            .buttonStyle(.cartoonPress)
        }

        if entries.isEmpty {
            Text(isToday ? "Nothing logged yet. Tap + to add food." : "Nothing logged on this day.")
                .font(Cartoon.script(18))
                .padding(.horizontal, 26)
        }
        ForEach(entries) { entry in
            let isFavorite = Favorites.contains(entry.template, in: favorites)
            Button { open(.edit(entry)) } label: {
                mealCard(symbol: entry.source.symbol, title: entry.name,
                         detail: entry.timestamp.formatted(date: .omitted, time: .shortened),
                         calories: entry.calories, isFavorite: isFavorite)
            }
            .buttonStyle(.cartoonPress)
            // On the leading side only: swiping the other way slides to the Weight page.
            .swipeActions(edge: .leading) {
                Button(isFavorite ? "Unfavorite" : "Favorite", systemImage: isFavorite ? "star.slash" : "star.fill") {
                    Favorites.toggle(entry.template, in: favorites, context: context)
                }
                .tint(palette.button)
                Button("Delete", systemImage: "trash", role: .destructive) { delete(entry) }
                    .tint(Cartoon.red)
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

    private func open(_ sheet: ActiveSheet) {
        Haptics.light()
        activeSheet = sheet
    }

    private func delete(_ entry: FoodEntry) {
        context.delete(entry)
        Haptics.removed()
    }

    private func mealCard(symbol: String, title: String, detail: String, calories: Int? = nil,
                          isFavorite: Bool = false, fill: Color = Cartoon.cream) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .frame(width: 42, height: 42)
                .background {
                    Circle().fill(calories == nil ? Cartoon.cream : palette.tab)
                    Circle().strokeBorder(Cartoon.ink, lineWidth: 3)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(Cartoon.display(19))
                        .kerning(0.4)
                        .lineLimit(2)
                    if isFavorite {
                        Image(systemName: "star.fill").font(.caption).accessibilityLabel("Favorite")
                    }
                }
                Text(detail).font(Cartoon.script(15, relativeTo: .subheadline))
            }
            Spacer(minLength: 4)
            if let calories {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(calories.formatted()).font(Cartoon.display(21))
                    Text("kcal").font(Cartoon.script(16))
                }
                .fixedSize()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .cartoonCard(fill: fill)
        .padding(.horizontal, 22)
        .contentShape(.rect)
    }
}

/// Sunburst, hill and aged paper. The hill moves with the scroll and the sunburst turns slowly.
private struct Backdrop: View {
    let theme: CartoonTheme
    let hill: HillPosition

    var body: some View {
        let ground = theme.palette.ground
        ZStack(alignment: .top) {
            // No need to turn while the ground covers the sky.
            Sunburst(palette: theme.palette, isPaused: hill.y < 0)
            GeometryReader { geometry in
                Hill()
                    .fill(ground)
                    .stroke(Cartoon.ink, lineWidth: 4)
                    .frame(height: geometry.size.height + 200)
                    // Once the hill passes the top, hold it there so the ground fills the screen.
                    .offset(y: max(hill.y - 38, -100))
            }
            Image("Paper").resizable().opacity(0.9)
            RadialGradient(colors: [.clear, Cartoon.ink.opacity(0.34)], center: .center, startRadius: 260, endRadius: 560)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Keeps meals from showing behind the clock once the picture has scrolled away.
private struct ClockShade: View {
    let color: Color
    let hill: HillPosition
    let height: CGFloat

    var body: some View {
        LinearGradient(stops: [.init(color: color, location: 0), .init(color: color, location: 0.8),
                               .init(color: color.opacity(0), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: height + 12)
            .opacity(hill.y < height ? 1 : 0)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Tab bar

struct CartoonTabBar: View {
    static let height: CGFloat = 58
    static let bottomPadding: CGFloat = 26

    @Binding var tab: AppTab
    let position: PagerPosition
    @Binding var isAddMenuOpen: Bool
    let palette: CartoonTheme.Palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let itemWidth: CGFloat = 96

    var body: some View {
        HStack {
            HStack(spacing: 0) {
                item("Today", symbol: "clock", value: .today)
                item("Weight", symbol: "scalemass", value: .weight)
            }
            // Slides along with the pages, following the finger.
            .background(alignment: .leading) {
                Capsule().fill(palette.tab)
                    .frame(width: Self.itemWidth)
                    .offset(x: position.progress * Self.itemWidth)
            }
            .padding(5)
            .cartoonCard(radius: Self.height / 2)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isTabBar)
            Spacer()
            Group {
                if tab == .today {
                    AddFoodButton(isOpen: $isAddMenuOpen, palette: palette)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: tab)
        }
        .frame(height: Self.height)
        .padding(.horizontal, 22)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func item(_ title: String, symbol: String, value: AppTab) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.35)) {
                tab = value
                isAddMenuOpen = false
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 16, weight: .black))
                Text(title).font(Cartoon.display(18)).kerning(0.3)
            }
            .foregroundStyle(Cartoon.ink)
            .frame(width: Self.itemWidth, height: 48)
            .contentShape(.capsule)
        }
        .buttonStyle(.cartoonPress)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }
}
