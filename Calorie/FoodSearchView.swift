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
            // The title makes way for results once there's something to look for.
            CleanForm(subtitle: trimmedQuery.isEmpty ? "Add food" : "Search foods",
                        title: trimmedQuery.isEmpty ? "Search foods" : nil, onClose: { dismiss() }) {
                VStack(spacing: 12) {
                    CleanSearchField(prompt: scope == .basics ? "Banana, scrambled eggs…" : "Cheerios, Clif Bar…", text: $query)
                        .focused($searchFocused)
                        .onSubmit { if scope == .brands { searchBrands() } }
                    SegmentedPicker(title: "Search in", selection: $scope, options: [(.basics, "Basics"), (.brands, "Brands")])
                }
                .containerValue(\.isBareRow, true)

                if trimmedQuery.isEmpty {
                    prompt
                } else {
                    switch scope {
                    case .basics: basicsResults
                    case .brands: brandResults
                    }
                }
            }
            .navigationDestination(for: FoodItem.self) { food in
                FoodAmountView(food: food) { dismiss() }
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
        CleanNotice(symbol: scope == .basics ? "carrot.fill" : "cart.fill",
                      title: scope == .basics ? "Everyday foods" : "Packaged foods",
                      text: scope == .basics
                          ? "Fruit, meat, drinks and common dishes. Works offline."
                          : "Search by name or brand. Your search is sent to Open Food Facts.")
    }

    @ViewBuilder
    private var basicsResults: some View {
        if basicsFailed {
            CleanNotice(symbol: "exclamationmark.triangle.fill", title: "Food list unavailable",
                          text: "The built-in food list couldn't be opened. Try Brands instead.")
        } else if !basics.isEmpty {
            Section {
                ForEach(basics) { FoodRow(food: $0) }
            } footer: {
                Text("From USDA FoodData Central.")
            }
        } else if basicsQuery == trimmedQuery {
            CleanNotice(symbol: "magnifyingglass", title: "No matches",
                          text: "No basic foods match “\(trimmedQuery)”.", actionTitle: "Search brands") { scope = .brands }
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
            .padding(.vertical, 14)
        case .results(let foods) where foods.isEmpty:
            CleanNotice(symbol: "magnifyingglass", title: "No matches",
                          text: "No packaged foods with nutrition data match “\(trimmedQuery)”. Try fewer words, or scan the barcode.")
        case .results(let foods):
            Section {
                ForEach(foods) { FoodRow(food: $0) }
            } footer: {
                Text("From Open Food Facts. Entries are added by the public, so check them against the package.")
            }
        case .failed(let message):
            CleanNotice(symbol: "wifi.exclamationmark", title: "Search failed", text: message,
                          actionTitle: "Try again", action: searchBrands)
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
        return [food.brand, portion?.name ?? "100 g"]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        NavigationLink(value: food) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name).lineLimit(2)
                    Text(detail).font(Clean.finePrint).foregroundStyle(Clean.dim).lineLimit(2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(food.calories(grams: food.portions.first?.grams ?? 100).formatted()).font(.system(.body, weight: .semibold))
                    Text("kcal").font(.system(.footnote, weight: .medium))
                }
                .fixedSize()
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
        CleanForm(subtitle: "Add food") {
            CleanCount(calories: draft.calories)
                .containerValue(\.isBareRow, true)

            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name).font(.system(.title3, weight: .semibold))
                    if let brand = food.brand {
                        Text(brand).font(.system(.subheadline, weight: .medium))
                    }
                }
            }

            Section("Amount") {
                if !food.portions.isEmpty {
                    MenuPickerRow(title: "Portion", selection: $portion, options: food.portions.map(Optional.some) + [nil]) { option in
                        option.map { "\($0.name) (\(gramText($0.grams)))" } ?? "Grams"
                    }
                }
                LabeledContent(portion == nil ? "Grams" : "How many") {
                    TextField("Amount", value: $amount, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(.title2, weight: .bold))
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
                            .buttonStyle(CleanChipStyle(isSelected: amount == count))
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            Section("Nutrition") {
                LabeledContent("Protein", value: draft.protein.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Carbs", value: draft.carbs.formatted(.number.precision(.fractionLength(0))) + " g")
                LabeledContent("Fat", value: draft.fat.formatted(.number.precision(.fractionLength(0))) + " g")
            }
        }
        // Switching to grams keeps the same weight; picking a portion starts at one of it.
        .onChange(of: portion) { old, new in
            if new == nil {
                amount = (amount * (old?.grams ?? 1)).rounded()
            } else {
                amount = 1
            }
        }
        .cleanAction("Add \(draft.calories.formatted()) calories", isDisabled: grams <= 0, savesWork: true) {
            context.insert(FoodEntry(draft, timestamp: .logTimestamp(for: logDay)))
            Haptics.saved()
            onSaved()
        }
    }
}
