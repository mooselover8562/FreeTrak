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
    @State private var logDate: LogDate?
    @State private var showsAllHistory = false
    @AppStorage(CartoonTheme.storageKey) private var themeIndex = 0

    private struct LogDate: Identifiable {
        let id: Date
    }

    /// Rows shown before "Show all".
    private static let historyPreview = 14

    private var palette: CartoonTheme.Palette { CartoonTheme(index: themeIndex).palette }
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
            CartoonForm(subtitle: "Weight") {
                if let latest = entries.first {
                    let value = WeightFormat.value(latest.kilograms, metric: usesMetric)
                        .formatted(.number.precision(.fractionLength(1)))
                    CartoonCount(text: value, caption: caption,
                                 label: "\(value) \(WeightFormat.unit(metric: usesMetric)). \(caption)")
                        .containerValue(\.isBareRow, true)
                    Section { logButton }
                    Section {
                        SegmentedPicker(title: "Range", selection: $range, options: ChartRange.allCases.map { ($0, $0.rawValue) })
                            .onChange(of: range) { selectedDate = nil }
                        chart
                    }
                } else {
                    CartoonTitle(text: "Step right up!")
                        .containerValue(\.isBareRow, true)
                    Section {
                        CartoonNotice(symbol: "scalemass.fill", title: "No weigh-ins yet",
                                      text: "Log your weight each night to see your trend.")
                    }
                    Section { logButton }
                }

                WeightReminderSection()

                if !entries.isEmpty {
                    Section("History") {
                        let shown = showsAllHistory ? entries : Array(entries.prefix(Self.historyPreview))
                        ForEach(Array(shown.enumerated()), id: \.element.persistentModelID) { index, entry in
                            historyRow(entry, previous: index + 1 < entries.count ? entries[index + 1] : nil)
                        }
                        if entries.count > shown.count {
                            Button("Show all \(entries.count)") { showsAllHistory = true }
                        }
                    }
                }
            }
            .sheet(item: $logDate) { LogWeightView(date: $0.id).preferredColorScheme(.light) }
        }
    }

    // MARK: - Summary

    private var logButton: some View {
        CartoonActionButton(title: hasLoggedToday ? "Update today's weight" : "Log today's weight",
                            symbol: hasLoggedToday ? "pencil" : "plus") { logDate = LogDate(id: .now) }
            .containerValue(\.isBareRow, true)
    }

    /// "Down 3.4 lb this month", or just the unit when there's nothing to compare with.
    private var caption: String {
        let points = chartEntries
        let unit = WeightFormat.unit(metric: usesMetric)
        guard points.count >= 2, let first = points.first, let last = points.last else {
            return usesMetric ? "Kilograms" : "Pounds"
        }
        let period = switch range {
        case .week: "this week"
        case .month: "this month"
        case .threeMonths: "in 3 months"
        case .year: "this year"
        case .all: "overall"
        }
        let delta = WeightFormat.value(last.kilograms - first.kilograms, metric: usesMetric)
        guard abs(delta) >= 0.05 else { return "Holding steady, \(unit)" }
        return "\(delta < 0 ? "Down" : "Up") \(abs(delta).formatted(.number.precision(.fractionLength(1)))) \(unit) \(period)"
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
                    .font(Cartoon.script(18))
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                Chart {
                    ForEach(points, id: \.persistentModelID) { entry in
                        let value = WeightFormat.value(entry.kilograms, metric: usesMetric)
                        AreaMark(x: .value("Date", entry.date, unit: .day),
                                 yStart: .value("Base", low),
                                 yEnd: .value("Weight", value))
                            .foregroundStyle(palette.ground.opacity(0.65))
                    }
                    // Ink first, then the color on top, for an outlined line.
                    ForEach([true, false], id: \.self) { isOutline in
                        ForEach(points, id: \.persistentModelID) { entry in
                            LineMark(x: .value("Date", entry.date, unit: .day),
                                     y: .value("Weight", WeightFormat.value(entry.kilograms, metric: usesMetric)),
                                     series: .value("Layer", isOutline ? "outline" : "line"))
                                .foregroundStyle(isOutline ? Cartoon.ink : palette.accent)
                                .lineStyle(StrokeStyle(lineWidth: isOutline ? 8 : 3.5, lineCap: .round, lineJoin: .round))
                        }
                    }
                    if let last = selected ?? points.last {
                        PointMark(x: .value("Date", last.date, unit: .day),
                                  y: .value("Weight", WeightFormat.value(last.kilograms, metric: usesMetric)))
                            .symbol {
                                Circle().fill(palette.tab).strokeBorder(Cartoon.ink, lineWidth: 3).frame(width: 18, height: 18)
                            }
                    }

                    if let selected {
                        RuleMark(x: .value("Date", selected.date, unit: .day))
                            .foregroundStyle(Cartoon.ink.opacity(0.5))
                            .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                VStack(spacing: 2) {
                                    Text(WeightFormat.string(selected.kilograms, metric: usesMetric))
                                        .font(Cartoon.display(18))
                                    Text(selected.date, format: .dateTime.month().day())
                                        .font(Cartoon.script(14, relativeTo: .caption))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .foregroundStyle(Cartoon.ink)
                                .background {
                                    RoundedRectangle(cornerRadius: 8).fill(Cartoon.white)
                                    RoundedRectangle(cornerRadius: 8).strokeBorder(Cartoon.ink, lineWidth: 2.5)
                                }
                            }
                    }
                }
                .chartYScale(domain: low...high)
                .chartXAxis {
                    AxisMarks { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Cartoon.ink.opacity(0.3))
                        AxisValueLabel().font(Cartoon.finePrint).foregroundStyle(Cartoon.ink)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Cartoon.ink.opacity(0.3))
                        AxisValueLabel().font(Cartoon.finePrint).foregroundStyle(Cartoon.ink)
                    }
                }
                .chartXSelection(value: $selectedDate)
                .frame(height: 220)
                .padding(.top, 14)
            }
        }
    }

    // MARK: - History

    private func historyRow(_ entry: WeightEntry, previous: WeightEntry?) -> some View {
        Button {
            Haptics.light()
            logDate = LogDate(id: entry.date)
        } label: {
            HStack {
                Text(entry.date, format: .dateTime.weekday(.abbreviated).month().day())
                Spacer()
                if let previous {
                    let delta = WeightFormat.value(entry.kilograms - previous.kilograms, metric: usesMetric)
                    if abs(delta) >= 0.05 {
                        Text((delta > 0 ? "+" : "−") + abs(delta).formatted(.number.precision(.fractionLength(1))))
                            .font(Cartoon.finePrint)
                    }
                }
                Text(WeightFormat.string(entry.kilograms, metric: usesMetric))
            }
        }
        .buttonStyle(CartoonRowStyle(showsChevron: true))
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) {
                context.delete(entry)
                Haptics.removed()
            }
        }
    }
}
