//
//  ContentView.swift
//  Calorie
//
//  Created by Luca Petroni on 10/16/26.
//

import SwiftUI
import SwiftData
import PhotosUI

/// The ways to add food, offered by the + button beside the tab bar.
enum AddAction: Equatable {
    case recents, search, quickAdd, scan, describe, camera, library
}

private enum ActiveSheet: Identifiable {
    case photo(UIImage), text, search, barcode, quickLog, settings, recents, calendar, edit(FoodEntry)
    var id: String {
        switch self {
        case .photo: "photo"
        case .text: "text"
        case .search: "search"
        case .barcode: "barcode"
        case .quickLog: "quickLog"
        case .settings: "settings"
        case .recents: "recents"
        case .calendar: "calendar"
        case .edit(let entry): "edit-\(entry.persistentModelID.hashValue)"
        }
    }
}

/// The food log for any day: calories left, macros, entries, and the ways to add food.
struct ContentView: View {
    @Binding var addRequest: AddAction?
    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Calendar.current.startOfDay(for: .now)
    @State private var day = Calendar.current.startOfDay(for: .now)

    @State private var activeSheet: ActiveSheet?
    @State private var showCamera = false
    @State private var capturedImage: UIImage?
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?

    private var daySelection: Binding<Date> {
        Binding { day } set: { day = min(Calendar.current.startOfDay(for: $0), today) }
    }

    var body: some View {
        NavigationStack {
            DayLogList(day: day, today: today, activeSheet: $activeSheet)
                .navigationTitle(day.dayTitle)
                .navigationSubtitle(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { activeSheet = .calendar } label: {
                            Image(systemName: "calendar")
                        }
                    }
                    if day != today {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Today") { day = today }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { activeSheet = .settings } label: {
                            Image(systemName: "gearshape")
                        }
                    }
                }
        }
        .background { TodayWidgetSync(today: today).id(today) }
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
                case .photo(let image): PhotoLogView(image: image)
                case .text: TextLogView()
                case .search: FoodSearchView()
                case .barcode: BarcodeFlowView()
                case .quickLog: QuickLogView()
                case .settings: SettingsView()
                case .recents: RecentFoodsView()
                case .edit(let entry): EditEntryView(entry: entry)
                case .calendar: calendarSheet
                }
            }
            .environment(\.logDay, day)
        }
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
            if let image = capturedImage {
                capturedImage = nil
                activeSheet = .photo(image)
            }
        }) {
            CameraPicker { capturedImage = $0 }
                .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showLibrary, selection: $libraryItem, matching: .images)
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    activeSheet = .photo(image)
                }
                libraryItem = nil
            }
        }
        // Roll over at midnight, or when the app comes back on a new day.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in rollOver() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { rollOver() } }
        .onChange(of: addRequest) { _, action in
            guard let action else { return }
            addRequest = nil
            switch action {
            case .recents: activeSheet = .recents
            case .search: activeSheet = .search
            case .quickAdd: activeSheet = .quickLog
            case .scan: activeSheet = .barcode
            case .describe: activeSheet = .text
            case .camera: showCamera = true
            case .library: showLibrary = true
            }
        }
    }

    private func rollOver() {
        let newToday = Calendar.current.startOfDay(for: .now)
        guard newToday != today else { return }
        if day == today { day = newToday }
        today = newToday
    }

    private var calendarSheet: some View {
        NavigationStack {
            ScrollView {
                GoalCalendarView(selection: daySelection, today: today) { activeSheet = nil }
                    .padding(.top, 8)
            }
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { activeSheet = nil }
                }
            }
        }
        .presentationDetents([.fraction(0.65), .large])
    }

}

/// Round + button that sits beside the tab bar and opens the ways to add food.
struct AddFoodButton: View {
    @Binding var request: AddAction?

    var body: some View {
        Menu {
            Button("Recents and Favorites", systemImage: "clock.arrow.circlepath") { request = .recents }
            Button("Search Foods", systemImage: "magnifyingglass") { request = .search }
            Button("Quick Add Calories", systemImage: "bolt") { request = .quickAdd }
            Button("Scan Barcode", systemImage: "barcode.viewfinder") { request = .scan }
            Button("Describe a Meal", systemImage: "text.bubble") { request = .describe }
            Divider()
            Button("Choose from Library", systemImage: "photo.on.rectangle") { request = .library }
            Button("Take Photo", systemImage: "camera") { request = .camera }
                .disabled(!CameraPicker.isAvailable)
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .frame(width: 44, height: 44)
        }
        .menuOrder(.fixed)
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .accessibilityLabel("Add Food")
    }
}

// MARK: - Day log

private struct DayLogList: View {
    @Environment(\.modelContext) private var context
    @Query private var entries: [FoodEntry]
    @Query private var favorites: [SavedFood]
    @AppStorage("calorieGoal") private var goal = 2000
    @AppStorage(ProfileKey.weightKg) private var weightKg = 70.0
    @AppStorage(AIProvider.selectionKey) private var providerRaw = AIProvider.gemini.rawValue

    let day: Date
    let today: Date
    @Binding var activeSheet: ActiveSheet?

    init(day: Date, today: Date, activeSheet: Binding<ActiveSheet?>) {
        self.day = day
        self.today = today
        _activeSheet = activeSheet
        let start = day
        let end = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        _entries = Query(filter: #Predicate<FoodEntry> { $0.timestamp >= start && $0.timestamp < end },
                         sort: \.timestamp, order: .reverse)
    }

    private var totalCalories: Int { entries.reduce(0) { $0 + $1.calories } }
    private func total(_ keyPath: KeyPath<FoodEntry, Double>) -> Double {
        entries.reduce(0) { $0 + $1[keyPath: keyPath] }
    }

    private var macroGoals: MacroGoals { .recommended(calories: goal, weightKg: weightKg) }

    var body: some View {
        List {
            Section { summary }

            if AIProvider.current.apiKey == nil {
                Section {
                    Button { activeSheet = .settings } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Turn On Photo Logging")
                                    .font(.headline)
                                    .foregroundStyle(Color.primary)
                                Text("Log a meal from a photo or a quick description. Setup takes about a minute.")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.secondary)
                            }
                        } icon: {
                            Image(systemName: "camera.viewfinder")
                                .foregroundStyle(Theme.calories)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Section {
                if entries.isEmpty {
                    Text(day == today ? "Nothing logged yet. Tap + to add food." : "Nothing logged on this day.")
                        .foregroundStyle(.secondary)
                }
                ForEach(entries) { entry in
                    let isFavorite = Favorites.contains(entry.template, in: favorites)
                    Button { activeSheet = .edit(entry) } label: {
                        EntryRow(entry: entry, isFavorite: isFavorite)
                    }
                    .tint(.primary)
                    .swipeActions(edge: .leading) {
                        Button(isFavorite ? "Unfavorite" : "Favorite",
                               systemImage: isFavorite ? "star.slash" : "star.fill") {
                            Favorites.toggle(entry.template, in: favorites, context: context)
                        }
                        .tint(Theme.calories)
                    }
                    .contextMenu {
                        Button(day == today ? "Log Again" : "Log Again Today",
                               systemImage: "arrow.counterclockwise") {
                            context.insert(entry.template.makeEntry(at: .now))
                        }
                        Button(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                               systemImage: isFavorite ? "star.slash" : "star") {
                            Favorites.toggle(entry.template, in: favorites, context: context)
                        }
                        Button("Edit", systemImage: "pencil") { activeSheet = .edit(entry) }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            context.delete(entry)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(entries[index]) }
                }
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    Text("Meals")
                        .font(.title2.bold())
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Button("Recents") { activeSheet = .recents }
                        .font(.body)
                }
                .textCase(nil)
                .padding(.bottom, 4)
            }
        }
    }

    private var summary: some View {
        let remaining = goal - totalCalories
        let isOver = remaining < 0
        let goals = macroGoals
        let protein = total(\.protein), carbs = total(\.carbs), fat = total(\.fat)

        return VStack(spacing: 14) {
            HStack(spacing: 18) {
                MacroRings(rings: [
                    RingValue(progress: progress(Double(totalCalories), Double(goal)),
                              color: isOver ? Theme.over : Theme.calories),
                    RingValue(progress: progress(protein, goals.protein), color: Theme.protein),
                    RingValue(progress: progress(carbs, goals.carbs), color: Theme.carbs),
                    RingValue(progress: progress(fat, goals.fat), color: Theme.fat),
                ], lineWidth: 12)
                .frame(width: 136, height: 136)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Calories")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOver ? Theme.over : Theme.calories)
                    Text("\(abs(remaining))")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: remaining)
                    Text(isOver ? "over \(goal.formatted()) kcal" : "left of \(goal.formatted()) kcal")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }

            Divider()

            HStack(alignment: .top, spacing: 8) {
                MacroColumn(label: "Protein", color: Theme.protein, value: protein, goal: goals.protein)
                MacroColumn(label: "Carbs", color: Theme.carbsText, value: carbs, goal: goals.carbs)
                MacroColumn(label: "Fat", color: Theme.fat, value: fat, goal: goals.fat)
            }
        }
        .padding(.vertical, 8)
    }

    private func progress(_ value: Double, _ goal: Double) -> Double {
        goal > 0 ? value / goal : 0
    }
}

// MARK: - Widget

/// Keeps the widget on today's totals, whichever day the user is viewing.
private struct TodayWidgetSync: View {
    @Query private var entries: [FoodEntry]
    @AppStorage("calorieGoal") private var goal = 2000
    @AppStorage(ProfileKey.weightKg) private var weightKg = 70.0

    init(today: Date) {
        _entries = Query(filter: #Predicate<FoodEntry> { $0.timestamp >= today })
    }

    private var snapshot: TodaySnapshot {
        func total(_ keyPath: KeyPath<FoodEntry, Double>) -> Double {
            entries.reduce(0) { $0 + $1[keyPath: keyPath] }
        }
        let goals = MacroGoals.recommended(calories: goal, weightKg: weightKg)
        return TodaySnapshot(date: .now, calories: entries.reduce(0) { $0 + $1.calories }, goal: goal,
                             protein: total(\.protein), carbs: total(\.carbs), fat: total(\.fat),
                             proteinGoal: goals.protein, carbsGoal: goals.carbs, fatGoal: goals.fat)
    }

    var body: some View {
        Color.clear
            .onAppear { WidgetSync.update(snapshot) }
            .onChange(of: snapshot) { WidgetSync.update(snapshot) }
    }
}

// MARK: - Subviews

private struct MacroColumn: View {
    let label: String
    let color: Color
    let value: Double
    let goal: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(Int(value.rounded()))")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .contentTransition(.numericText())
                Text(" / \(Int(goal.rounded())) g")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(Int(value.rounded())) of \(Int(goal.rounded())) grams")
    }
}

private struct EntryRow: View {
    let entry: FoodEntry
    var isFavorite = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.source.symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.calories)
                .frame(width: 34, height: 34)
                .background(Theme.calories.opacity(0.18), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    HStack(spacing: 4) {
                        Text(entry.name).lineLimit(1)
                        if isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(Theme.calories)
                                .accessibilityLabel("Favorite")
                        }
                    }
                    Spacer()
                    Text("\(entry.calories) kcal")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Text(entry.timestamp, format: .dateTime.hour().minute())
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    ContentView(addRequest: .constant(nil))
        .modelContainer(for: [FoodEntry.self, SavedFood.self], inMemory: true)
}
