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
    @State private var pagerPosition = PagerPosition()
    @State private var addRequest: AddAction?
    @State private var isAddMenuOpen = false

    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0
    @Environment(\.scenePhase) private var scenePhase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func closeAddMenu() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { isAddMenuOpen = false }
    }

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
                    TabPager(tab: $tab, position: pagerPosition) {
                        ContentView(addRequest: $addRequest, theme: theme)
                    } weight: {
                        WeightView()
                            .contentMargins(.bottom, CartoonTabBar.height + 18, for: .scrollContent)
                    }
                    .accessibilityHidden(isAddMenuOpen)
                    .sensoryFeedback(.selection, trigger: tab)
                    .overlay {
                        GeometryReader { geometry in
                            let barPadding = CartoonTabBar.bottomPadding - geometry.safeAreaInsets.bottom
                            if isAddMenuOpen {
                                // Catches taps outside the menu.
                                Cartoon.ink.opacity(0.18)
                                    .ignoresSafeArea()
                                    .onTapGesture(perform: closeAddMenu)
                                    .accessibilityHidden(true)
                                    .transition(.opacity)
                                AddFoodMenu(palette: theme.palette) { action in
                                    closeAddMenu()
                                    addRequest = action
                                } onClose: {
                                    closeAddMenu()
                                }
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.1, anchor: .bottomTrailing).combined(with: .opacity))
                                .padding(.trailing, 22)
                                .padding(.bottom, barPadding + CartoonTabBar.height + 14)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            }
                            CartoonTabBar(tab: $tab, position: pagerPosition, isAddMenuOpen: $isAddMenuOpen, palette: theme.palette)
                                // Measured from the bottom edge of the screen, not from the home indicator.
                                .padding(.bottom, barPadding)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                        .ignoresSafeArea(.keyboard)
                    }
                } else {
                    OnboardingView()
                }
            }
            .animation(.default, value: hasCompletedOnboarding)
            .preferredColorScheme(theme.statusBarScheme)
            .tint(Cartoon.ink)
            // The widget passes along its picture, so the app opens matching it.
            .onOpenURL { url in
                if let shown = CartoonTheme(url: url) { themeIndex = shown.rawValue }
            }
            // Swap pictures on the way out, so the new one is ready when the app is next opened.
            .onChange(of: scenePhase) { _, phase in if phase == .background { CartoonTheme.advance() } }
        }
        .modelContainer(for: [FoodEntry.self, WeightEntry.self, SavedFood.self])
    }
}
