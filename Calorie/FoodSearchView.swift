//
//  FoodSearchView.swift
//  Calorie
//

import SwiftUI
import SwiftData

/// Search by name → pick a food → pick an amount → save.
struct FoodSearchView: View {
    @Environment(\.dismiss) private var dismiss

    private enum Scope: Hashable { case basics, brands }

    private enum BrandPhase {
        case idle
        case loading
        case results([FoodItem])
        case failed(String)
    }

    @State private var query = ""
    @State private var scope: Scope = .basics
    @State private var basics: [FoodItem] = []
    @State private var basicsQuery = ""
    @State private var basicsFailed = false
    @State private var brandPhase: BrandPhase = .idle
    @State private var brandTask: Task<Void, Never>?
    @FocusState private var searchFocused: Bool

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            List {
                if trimmedQuery.isEmpty {
                    prompt
                } else {
                    switch scope {
                    case .basics: basicsResults
                    case .brands: brandResults
                    }
                }
            }
            .contentMargins(.top, 8, for: .scrollContent)
            .safeAreaInset(edge: .top) {
                Picker("Search in", selection: $scope) {
                    Text("Basics").tag(Scope.basics)
                    Text("Brands").tag(Scope.brands)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 6)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: scope == .basics ? "Banana, scrambled eggs, rice…" : "Cheerios, Clif Bar…")
            .searchFocused($searchFocused)
            .autocorrectionDisabled()
            .onSubmit(of: .search) { if scope == .brands { searchBrands() } }
            .navigationTitle("Search Foods")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: FoodItem.self) { food in
                FoodAmountView(food: food) { dismiss() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { if query.isEmpty { searchFocused = true } }
            .onDisappear { brandTask?.cancel() }
            .onChange(of: query) { resetBrands() }
            .onChange(of: scope) { if scope == .brands, case .idle = brandPhase { searchBrands() } }
            .task(id: query) { await searchBasics() }
        }
    }

    // MARK: Results

    private var prompt: some View {
        ContentUnavailableView {
            Label(scope == .basics ? "Search Basic Foods" : "Search Brands", systemImage: "magnifyingglass")
        } description: {
            Text(scope == .basics
                 ? "Fruit, meat, drinks and common dishes. Works offline."
                 : "Packaged foods by name or brand. Your search is sent to Open Food Facts.")
        }
        .listRowBackground(Color.clear)
    }

    @ViewBuilder
    private var basicsResults: some View {
        if basicsFailed {
            ContentUnavailableView("Food List Unavailable", systemImage: "exclamationmark.triangle",
                                   description: Text("The built-in food list couldn't be opened. Try Brands instead."))
        } else if !basics.isEmpty {
            Section {
                ForEach(basics) { FoodRow(food: $0) }
            } footer: {
                Text("From USDA FoodData Central.")
            }
        } else if basicsQuery == trimmedQuery {
            ContentUnavailableView {
                Label("No Matches", systemImage: "magnifyingglass")
            } description: {
                Text("No basic foods match “\(trimmedQuery)”.")
            } actions: {
                Button("Search Brands") { scope = .brands }
            }
        }
    }

    @ViewBuilder
    private var brandResults: some View {
        switch brandPhase {
        case .idle:
            Button("Search for “\(trimmedQuery)”", systemImage: "magnifyingglass", action: searchBrands)
        case .loading:
            HStack {
                Spacer()
                ProgressView("Searching brands…")
                Spacer()
            }
            .listRowBackground(Color.clear)
        case .results(let foods) where foods.isEmpty:
            ContentUnavailableView("No Matches", systemImage: "magnifyingglass",
                                   description: Text("No packaged foods with nutrition data match “\(trimmedQuery)”. Try fewer words, or scan the barcode."))
        case .results(let foods):
            Section {
                ForEach(foods) { FoodRow(food: $0) }
            } footer: {
                Text("From Open Food Facts. Entries are added by the public, so check them against the package.")
            }
        case .failed(let message):
            ContentUnavailableView {
                Label("Search Failed", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again", action: searchBrands)
            }
        }
    }

    // MARK: Searching

    private func searchBasics() async {
        let text = trimmedQuery
        guard !text.isEmpty else {
            basics = []
            basicsQuery = ""
            return
        }
        do {
            let list = try await BasicFoods.shared.value
            let found = await Task.detached(priority: .userInitiated) { list.search(text) }.value
            guard !Task.isCancelled else { return }
            basics = found
            basicsQuery = text
        } catch {
            basicsFailed = true
        }
    }

    private func resetBrands() {
        brandTask?.cancel()
        brandPhase = .idle
    }

    /// Runs only when asked, not on every keystroke: Open Food Facts limits how often apps can search.
    private func searchBrands() {
        let text = trimmedQuery
        guard !text.isEmpty else { return }
        brandTask?.cancel()
        brandPhase = .loading
        brandTask = Task {
            do {
                let foods = try await FoodDatabase.search(text)
                guard !Task.isCancelled else { return }
                brandPhase = .results(foods)
            } catch {
                guard !Task.isCancelled else { return }
                brandPhase = .failed(error.localizedDescription)
            }
        }
    }
}

private struct FoodRow: View {
    let food: FoodItem

    private var detail: String {
        let portion = food.portions.first
        let calories = food.calories(grams: portion?.grams ?? 100)
        return [food.brand, "\(calories) kcal", portion?.name ?? "100 g"]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        NavigationLink(value: food) {
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name).lineLimit(2)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}

/// Choose how much of a food was eaten, then log it.
private struct FoodAmountView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.logDay) private var logDay
    let food: FoodItem
    let onSaved: () -> Void

    /// Nil means the amount is in grams.
    @State private var portion: FoodItem.Portion?
    @State private var amount: Double
    @FocusState private var amountFocused: Bool

    init(food: FoodItem, onSaved: @escaping () -> Void) {
        self.food = food
        self.onSaved = onSaved
        _portion = State(initialValue: food.portions.first)
        _amount = State(initialValue: food.portions.isEmpty ? 100 : 1)
    }

    private var grams: Double { max(amount, 0) * (portion?.grams ?? 1) }

    private func gramText(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1))) + " g"
    }

    var body: some View {
        let draft = food.draft(grams: grams)
        Form {
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name).font(.headline)
                    if let brand = food.brand {
                        Text(brand).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }

            Section("Amount") {
                if !food.portions.isEmpty {
                    Picker("Portion", selection: $portion) {
                        ForEach(food.portions, id: \.self) { option in
                            Text("\(option.name) (\(gramText(option.grams)))").tag(Optional(option))
                        }
                        Text("Grams").tag(FoodItem.Portion?.none)
                    }
                    .pickerStyle(.navigationLink)
                }
                LabeledContent(portion == nil ? "Grams" : "How many") {
                    TextField("Amount", value: $amount, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.title3.bold())
                        .focused($amountFocused)
                }
                if portion != nil {
                    HStack {
                        ForEach([0.5, 1, 2, 3], id: \.self) { count in
                            Button(count == 0.5 ? "½" : "\(Int(count))") {
                                amountFocused = false
                                amount = count
                            }
                            .accessibilityLabel(count == 0.5 ? "Half" : "\(Int(count))")
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }

            Section("Nutrition") {
                LabeledContent("Calories", value: "\(draft.calories) kcal")
                LabeledContent("Protein", value: draft.protein.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Carbs", value: draft.carbs.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Fat", value: draft.fat.formatted(.number.precision(.fractionLength(0))) + " g")
            }
        }
        .navigationTitle("Add Food")
        .navigationBarTitleDisplayMode(.inline)
        // Switching to grams keeps the same weight; picking a portion starts at one of it.
        .onChange(of: portion) { old, new in
            if new == nil {
                amount = (amount * (old?.grams ?? 1)).rounded()
            } else {
                amount = 1
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    context.insert(FoodEntry(draft, timestamp: .logTimestamp(for: logDay)))
                    onSaved()
                }
                .disabled(grams <= 0)
            }
        }
    }
}
