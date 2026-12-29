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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func closeAddMenu() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { isAddMenuOpen = false }
    }

    init() {
        AIProvider.migrateModelDefaults()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasCompletedOnboarding {
                    TabPager(tab: $tab, position: pagerPosition) {
                        ContentView(addRequest: $addRequest)
                    } weight: {
                        WeightView()
                            .contentMargins(.bottom, CleanTabBar.height + 18, for: .scrollContent)
                    }
                    .accessibilityHidden(isAddMenuOpen)
                    .sensoryFeedback(.selection, trigger: tab)
                    .overlay {
                        GeometryReader { geometry in
                            let barPadding = CleanTabBar.bottomPadding - geometry.safeAreaInsets.bottom
                            TabBarFade()
                                .frame(maxHeight: .infinity, alignment: .bottom)
                                .ignoresSafeArea()
                            if isAddMenuOpen {
                                // Catches taps outside the menu.
                                Color.black.opacity(0.35)
                                    .ignoresSafeArea()
                                    .onTapGesture(perform: closeAddMenu)
                                    .accessibilityHidden(true)
                                    .transition(.opacity)
                                AddFoodMenu { action in
                                    closeAddMenu()
                                    addRequest = action
                                } onClose: {
                                    closeAddMenu()
                                }
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.1, anchor: .bottomTrailing).combined(with: .opacity))
                                .padding(.trailing, Clean.margin)
                                .padding(.bottom, barPadding + CleanTabBar.height + 14)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            }
                            CleanTabBar(tab: $tab, position: pagerPosition, isAddMenuOpen: $isAddMenuOpen)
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
            .tint(Clean.ink)
        }
        .modelContainer(for: [FoodEntry.self, WeightEntry.self, SavedFood.self])
    }
}
