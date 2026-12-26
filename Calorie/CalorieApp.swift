//
//  CalorieApp.swift
//  Calorie
//
//  Created by Luca Petroni on 10/16/26.
//

import SwiftUI
import SwiftData

@main
struct CalorieApp: App {
    @AppStorage(ProfileKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @State private var tab = AppTab.today
    @State private var addRequest: AddAction?

    private enum AppTab { case today, weight }

    init() {
        AIProvider.migrateModelDefaults()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasCompletedOnboarding {
                    TabView(selection: $tab) {
                        Tab("Today", systemImage: "flame.fill", value: AppTab.today) {
                            ContentView(addRequest: $addRequest)
                        }
                        Tab("Weight", systemImage: "scalemass.fill", value: AppTab.weight) {
                            WeightView()
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if tab == .today {
                            AddFoodButton(request: $addRequest)
                                .padding(.trailing, 20)
                                .offset(y: 8)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(.snappy, value: tab)
                } else {
                    OnboardingView()
                }
            }
            .animation(.default, value: hasCompletedOnboarding)
            .preferredColorScheme(.dark)
            .tint(Theme.calories)
        }
        .modelContainer(for: [FoodEntry.self, WeightEntry.self, SavedFood.self])
    }
}
