//
//  CalorieApp.swift
//  Calorie
//
//  Created by Luca Petroni on 10/16/26.
//

import SwiftUI
import SwiftData

enum AppTab { case today, weight }

@main
struct CalorieApp: App {
    @AppStorage(ProfileKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @State private var tab = AppTab.today
    @State private var addRequest: AddAction?

    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0
    @Environment(\.scenePhase) private var scenePhase

    private var theme: CartoonTheme { CartoonTheme(index: themeIndex) }

    init() {
        AIProvider.migrateModelDefaults()
        Cartoon.registerFonts()
        CartoonTheme.advance()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasCompletedOnboarding {
                    TabView(selection: $tab) {
                        Tab("Today", systemImage: "flame.fill", value: AppTab.today) {
                            ContentView(addRequest: $addRequest, theme: theme)
                                .toolbarVisibility(.hidden, for: .tabBar)
                        }
                        Tab("Weight", systemImage: "scalemass.fill", value: AppTab.weight) {
                            WeightView()
                                .contentMargins(.bottom, CartoonTabBar.height + 18, for: .scrollContent)
                                .toolbarVisibility(.hidden, for: .tabBar)
                        }
                    }
                    .overlay {
                        GeometryReader { geometry in
                            CartoonTabBar(tab: $tab, addRequest: $addRequest, palette: theme.palette)
                                // Measured from the bottom edge of the screen, not from the home indicator.
                                .padding(.bottom, CartoonTabBar.bottomPadding - geometry.safeAreaInsets.bottom)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                        .ignoresSafeArea(.keyboard)
                    }
                    .animation(.snappy, value: tab)
                } else {
                    OnboardingView()
                }
            }
            .animation(.default, value: hasCompletedOnboarding)
            .preferredColorScheme(hasCompletedOnboarding && tab == .today ? theme.statusBarScheme : .dark)
            .tint(Theme.calories)
            // Swap pictures on the way out, so the new one is ready when the app is next opened.
            .onChange(of: scenePhase) { _, phase in if phase == .background { CartoonTheme.advance() } }
        }
        .modelContainer(for: [FoodEntry.self, WeightEntry.self, SavedFood.self])
    }
}
