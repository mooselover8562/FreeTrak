//
//  RecentFoodsView.swift
//  Calorie
//

import SwiftUI
import SwiftData

enum Favorites {
    static func contains(_ template: FoodTemplate, in favorites: [SavedFood]) -> Bool {
        favorites.contains { $0.template.key == template.key }
    }

    static func toggle(_ template: FoodTemplate, in favorites: [SavedFood], context: ModelContext) {
        let matches = favorites.filter { $0.template.key == template.key }
        if matches.isEmpty {
            context.insert(SavedFood(template))
        } else {
            matches.forEach(context.delete)
        }
        Haptics.toggled()
    }
}

/// One-tap re-logging of favorites and recently eaten foods.
struct RecentFoodsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.logDay) private var logDay
    @Query(sort: \SavedFood.name) private var favorites: [SavedFood]
    @Query private var history: [FoodEntry]

    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0
    @State private var search = ""
    @State private var addedCounts: [String: Int] = [:]
    @State private var addTrigger = 0

    init() {
        var descriptor = FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        descriptor.fetchLimit = 500
        _history = Query(descriptor)
    }

    private func matchesSearch(_ template: FoodTemplate) -> Bool {
        search.isEmpty || template.name.localizedStandardContains(search)
    }

    private var favoriteTemplates: [FoodTemplate] {
        favorites.map(\.template).filter(matchesSearch)
    }

    /// Most recent first, one row per food, favorites left out since they have their own section.
    private var recentTemplates: [FoodTemplate] {
        var seen = Set(favorites.map(\.template.key))
        var result: [FoodTemplate] = []
        for entry in history {
            let template = entry.template
            guard seen.insert(template.key).inserted else { continue }
            if matchesSearch(template) { result.append(template) }
            if result.count == 30 { break }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            CartoonForm(subtitle: "Recents and favorites", title: "The usual?", onClose: { dismiss() }) {
                CartoonSearchField(prompt: "Search", text: $search)
                    .containerValue(\.isBareRow, true)

                if favoriteTemplates.isEmpty && recentTemplates.isEmpty {
                    CartoonNotice(symbol: search.isEmpty ? "clock.fill" : "magnifyingglass",
                                  title: search.isEmpty ? "Nothing here yet" : "No matches",
                                  text: search.isEmpty
                                      ? "Foods you log show up here so you can add them again with one tap."
                                      : "No favorites or recent foods match “\(search)”.")
                }

                if !favoriteTemplates.isEmpty {
                    Section("Favorites") {
                        ForEach(favoriteTemplates, id: \.key) { template in
                            row(template, isFavorite: true)
                        }
                    }
                }

                if !recentTemplates.isEmpty {
                    Section("Lately") {
                        ForEach(recentTemplates, id: \.key) { template in
                            row(template, isFavorite: false)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !Calendar.current.isDateInToday(logDay) {
                    Text("Adding to \(logDay.dayTitle)")
                        .font(Cartoon.display(16))
                        .foregroundStyle(Cartoon.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .cartoonCard(radius: 18)
                        .padding(.bottom, 8)
                }
            }
            .sensoryFeedback(.success, trigger: addTrigger)
        }
    }

    private func row(_ template: FoodTemplate, isFavorite: Bool) -> some View {
        let palette = CartoonTheme(index: themeIndex).palette
        let count = addedCounts[template.key] ?? 0
        return HStack(spacing: 4) {
            Button { Favorites.toggle(template, in: favorites, context: context) } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 36, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.cartoonPress)
            .accessibilityLabel(isFavorite ? "Remove \(template.name) from favorites" : "Add \(template.name) to favorites")

            Button { add(template) } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.name).kerning(0.3).lineLimit(2).multilineTextAlignment(.leading)
                        Text(template.detail).font(Cartoon.finePrint).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if count > 1 { Text("×\(count)").font(Cartoon.display(17)) }
                    CartoonBadge(symbol: count > 0 ? "checkmark" : "plus", fill: count > 0 ? palette.tab : palette.button,
                                 tint: count > 0 ? Cartoon.ink : palette.buttonIcon)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.cartoonPress)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Add \(template.name), \(template.detail)")
            .accessibilityValue(count > 0 ? "Added \(count)" : "")
            .accessibilityAction { add(template) }
        }
    }

    private func add(_ template: FoodTemplate) {
        context.insert(template.makeEntry(at: .logTimestamp(for: logDay)))
        addedCounts[template.key, default: 0] += 1
        addTrigger += 1
    }
}
