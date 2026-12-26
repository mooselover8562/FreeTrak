//
//  WeightView.swift
//  Calorie
//

import SwiftUI
import SwiftData
import Charts

/// Weight trend chart, nightly logging, reminder and history.
struct WeightView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WeightEntry.date, order: .reverse) private var entries: [WeightEntry]
    @AppStorage(ProfileKey.usesMetric) private var usesMetric = Locale.current.measurementSystem == .metric

    private enum ChartRange: String, CaseIterable, Identifiable {
        case week = "1W", month = "1M", threeMonths = "3M", year = "1Y", all = "All"
        var id: String { rawValue }
        var days: Int? {
            switch self {
            case .week: 7
            case .month: 30
            case .threeMonths: 90
            case .year: 365
            case .all: nil
            }
        }
    }

    @State private var range: ChartRange = .month
    @State private var showLog = false
    @State private var selectedDate: Date?

    /// Oldest first, limited to the selected range.
    private var chartEntries: [WeightEntry] {
        let ascending = entries.reversed()
        guard let days = range.days,
              let start = Calendar.current.date(byAdding: .day, value: -days,
                                                to: Calendar.current.startOfDay(for: .now)) else {
            return Array(ascending)
        }
        return ascending.filter { $0.date >= start }
    }

    private var hasLoggedToday: Bool {
        entries.first.map { Calendar.current.isDateInToday($0.date) } ?? false
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if entries.isEmpty {
                        ContentUnavailableView("No Weigh-Ins Yet", systemImage: "scalemass",
                                               description: Text("Log your weight each night to see your trend."))
                    } else {
                        summary
                        Picker("Range", selection: $range) {
                            ForEach(ChartRange.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: range) { selectedDate = nil }
                        chart
                    }
                }

                Section {
                    Button { showLog = true } label: {
                        Label(hasLoggedToday ? "Update Today's Weight" : "Log Today's Weight",
                              systemImage: "plus.circle.fill")
                            .font(.headline)
                    }
                }

                WeightReminderSection()
    
                if !entries.isEmpty {
                    Section("History") {
                        ForEach(Array(entries.enumerated()), id: \.element.persistentModelID) { index, entry in
                            historyRow(entry, previous: index + 1 < entries.count ? entries[index + 1] : nil)
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(entries[index]) }
                        }
                    }
                    }
            }
            .navigationTitle("Weight")
            .sheet(isPresented: $showLog) { LogWeightView() }
        }
    }

    // MARK: - Summary

    private var summary: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Current")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.calories)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(entries.first.map {
                        WeightFormat.value($0.kilograms, metric: usesMetric)
                            .formatted(.number.precision(.fractionLength(1)))
                    } ?? "—")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(WeightFormat.unit(metric: usesMetric))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let change = rangeChange {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(range == .all ? "Overall" : "Past \(range.rawValue)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(change)
                        .font(.system(.title3, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                }
            }
        }
    }

    private var rangeChange: String? {
        guard chartEntries.count >= 2, let first = chartEntries.first, let last = chartEntries.last else { return nil }
        let delta = WeightFormat.value(last.kilograms - first.kilograms, metric: usesMetric)
        let sign = delta > 0 ? "+" : delta < 0 ? "−" : ""
        return sign + abs(delta).formatted(.number.precision(.fractionLength(1))) + " " + WeightFormat.unit(metric: usesMetric)
    }

    // MARK: - Chart

    private var chart: some View {
        let points = chartEntries
        let values = points.map { WeightFormat.value($0.kilograms, metric: usesMetric) }
        let low = (values.min() ?? 0) - 1
        let high = (values.max() ?? 0) + 1
        let selected = selectedDate.flatMap { date in
            points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        }

        return Group {
            if points.isEmpty {
                Text("No weigh-ins in this range.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                Chart {
                    ForEach(points, id: \.persistentModelID) { entry in
                        let value = WeightFormat.value(entry.kilograms, metric: usesMetric)
                        AreaMark(x: .value("Date", entry.date, unit: .day),
                                 yStart: .value("Base", low),
                                 yEnd: .value("Weight", value))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(LinearGradient(colors: [Theme.calories.opacity(0.35),
                                                                     Theme.calories.opacity(0)],
                                                            startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Date", entry.date, unit: .day),
                                 y: .value("Weight", value))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(Theme.calories)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        PointMark(x: .value("Date", entry.date, unit: .day),
                                  y: .value("Weight", value))
                            .foregroundStyle(Theme.calories)
                            .symbolSize(points.count > 60 ? 0 : 28)
                    }

                    if let selected {
                        RuleMark(x: .value("Date", selected.date, unit: .day))
                            .foregroundStyle(Theme.calories.opacity(0.5))
                            .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                VStack(spacing: 2) {
                                    Text(WeightFormat.string(selected.kilograms, metric: usesMetric))
                                        .font(.system(.headline, design: .rounded))
                                    Text(selected.date, format: .dateTime.month().day())
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(.separator)))
                            }
                    }
                }
                .chartYScale(domain: low...high)
                .chartXAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(Color(.separator))
                        AxisValueLabel().foregroundStyle(.secondary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing) { _ in
                        AxisGridLine().foregroundStyle(Color(.separator))
                        AxisValueLabel().foregroundStyle(.secondary)
                    }
                }
                .chartXSelection(value: $selectedDate)
                .frame(height: 220)
                .padding(.top, 24)
            }
        }
    }

    // MARK: - History

    private func historyRow(_ entry: WeightEntry, previous: WeightEntry?) -> some View {
        HStack {
            Text(entry.date, format: .dateTime.weekday(.abbreviated).month().day().year())
            Spacer()
            if let previous {
                let delta = WeightFormat.value(entry.kilograms - previous.kilograms, metric: usesMetric)
                if abs(delta) >= 0.05 {
                    Text((delta > 0 ? "+" : "−") + abs(delta).formatted(.number.precision(.fractionLength(1))))
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Text(WeightFormat.string(entry.kilograms, metric: usesMetric))
                .fontWeight(.medium)
                .monospacedDigit()
        }
    }
}
