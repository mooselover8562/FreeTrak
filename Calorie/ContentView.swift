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

enum ActiveSheet: Identifiable {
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
    let theme: CartoonTheme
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
        CartoonDayLog(day: day, today: today, theme: theme, activeSheet: $activeSheet) { day = today }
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
            .preferredColorScheme(.light)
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
            GoalCalendarView(selection: daySelection, today: today) { activeSheet = nil }
        }
    }
}

/// Round + button beside the tab bar. Opens the ways to add food, and turns into an X while they show.
struct AddFoodButton: View {
    @Binding var isOpen: Bool
    let palette: CartoonTheme.Palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            Haptics.firm()
            withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.3)) { isOpen.toggle() }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 27, weight: .black))
                .foregroundStyle(palette.buttonIcon)
                .rotationEffect(.degrees(isOpen ? 45 : 0))
                .frame(width: 60, height: 60)
                .cartoonCard(fill: palette.button, radius: 30)
                .contentShape(.circle)
        }
        .buttonStyle(.cartoonPress)
        .accessibilityLabel(isOpen ? "Close Menu" : "Add Food")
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

#Preview {
    ContentView(addRequest: .constant(nil), theme: .pie)
        .modelContainer(for: [FoodEntry.self, SavedFood.self], inMemory: true)
}
