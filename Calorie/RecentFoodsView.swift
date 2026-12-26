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
    }
}

/// One-tap re-logging of favorites and recently eaten foods.
struct RecentFoodsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.logDay) private var logDay
    @Query(sort: \SavedFood.name) private var favorites: [SavedFood]
    @Query private var history: [FoodEntry]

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
            List {
                if favoriteTemplates.isEmpty && recentTemplates.isEmpty {
                    ContentUnavailableView(
                        search.isEmpty ? "Nothing Here Yet" : "No Matches",
                        systemImage: search.isEmpty ? "clock" : "magnifyingglass",
                        description: Text(search.isEmpty
                                           ? "Foods you log show up here so you can add them again with one tap."
                                           : "No favorites or recent foods match “\(search)”."))
                }

                if !favoriteTemplates.isEmpty {
                    Section("Favorites") {
                        ForEach(favoriteTemplates, id: \.key) { template in
                            row(template)
                                .swipeActions {
                                    Button("Unfavorite", systemImage: "star.slash") {
                                        Favorites.toggle(template, in: favorites, context: context)
                                    }
                                    .tint(Theme.muted)
                                }
                        }
                    }
                }

                if !recentTemplates.isEmpty {
                    Section("Recent") {
                        ForEach(recentTemplates, id: \.key) { template in
                            row(template)
                                .swipeActions(edge: .leading) {
                                    Button("Favorite", systemImage: "star.fill") {
                                        Favorites.toggle(template, in: favorites, context: context)
                                    }
                                    .tint(Theme.calories)
                                }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
            .navigationTitle("Recents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !Calendar.current.isDateInToday(logDay) {
                    Text("Adding to \(logDay.dayTitle)")
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassEffect()
                        .padding(.bottom, 8)
                }
            }
            .sensoryFeedback(.success, trigger: addTrigger)
        }
    }

    private func row(_ template: FoodTemplate) -> some View {
        Button { add(template) } label: {
            HStack(spacing: 12) {
                Image(systemName: template.source.symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(template.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                if let count = addedCounts[template.key] {
                    Label(count > 1 ? "×\(count)" : "Added", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.protein)
                        .labelStyle(.titleAndIcon)
                } else {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    private func add(_ template: FoodTemplate) {
        context.insert(template.makeEntry(at: .logTimestamp(for: logDay)))
        addedCounts[template.key, default: 0] += 1
        addTrigger += 1
    }
}
