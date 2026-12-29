//
//  Retro.swift
//  Calorie
//
//  The app's look: colors, lettering, flat panels and dot gauges, after 1960s radios.
//  Shared with the widget.
//

import SwiftUI

enum Retro {
    /// Painted body behind everything, and the lettering printed on it.
    static let body = Color(light: 0x7FA79C, dark: 0x1D1613)
    static let print = Color(light: 0x17302B, dark: 0xE9D8BD)

    /// Panels, and what goes on them.
    static let panel = Color(light: 0xF7EFD9, dark: 0x33241A)
    static let ink = Color(light: 0x2A2119, dark: 0xF6DFB8)
    static let dim = Color(light: 0x6B5E4B, dark: 0xB39A78)
    /// Unlit dots, dividers, chips and icon circles.
    static let soft = Color(light: 0xD9CDB1, dark: 0x5A4332)
    /// Text boxes inside panels.
    static let field = Color(light: 0xFFFBEF, dark: 0x45321F)
    /// The big calorie number.
    static let number = Color(light: 0x2A2119, dark: 0xFFC46B)

    /// Main buttons and the current choice, with white lettering.
    static let red = Color(light: 0xD8391F, dark: 0xE9462A)
    static let white = Color(hex: 0xFFFFFF)
    /// Red and green that stay readable as text on a panel.
    static let alert = Color(light: 0xB92D16, dark: 0xFF7F63)
    static let green = Color(light: 0x2F6B44, dark: 0x84C594)

    /// Calendar days: goal met, and everything else.
    static let metBlue = Color(light: 0x2F6DB5, dark: 0x3F7FC8)
    static let missedGray = Color(light: 0xCBC0A8, dark: 0x54443A)

    /// Side margin of every screen, and the gap between panels.
    static let margin: CGFloat = 20
    static let gap: CGFloat = 10
    static let radius: CGFloat = 18

    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Futura-Medium", size: size, relativeTo: style)
    }

    /// Small print and longer passages.
    static let finePrint = display(14, relativeTo: .footnote)
    /// For keys and model names, where letters like I and l must look different.
    static let code = Font.system(.subheadline, design: .monospaced, weight: .medium)
}

extension Color {
    /// Follows the phone's light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
    }
}

// MARK: - Dot gauge

/// Rows of dots that empty from the left as the day is used up. A red dot marks where you are now.
struct DotGauge: View {
    /// Share of the goal eaten. Above 1, the overshoot fills with red from the left.
    let used: Double
    var columns = 25
    var rows = 4
    var showsMarker = true
    var lit = Retro.ink
    var unlit = Retro.soft
    var marker = Retro.red

    private var count: Double { Double(columns * rows) }

    var body: some View {
        let position = min(max(used, 0), 1) * count
        let over = min(max(used - 1, 0), 1) * count
        ZStack {
            Dots(from: 0, to: count, columns: columns, rows: rows).fill(unlit)
            Dots(from: position, to: count, columns: columns, rows: rows).fill(lit)
            if showsMarker {
                Dots(from: position, to: count, columns: columns, rows: rows, firstOnly: true).fill(marker)
                Dots(from: 0, to: over, columns: columns, rows: rows).fill(marker)
            }
        }
        .aspectRatio((CGFloat(columns) - Dots.space) / (CGFloat(rows) - Dots.space), contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Whole dots between two points in a grid, counted down each column. Moving the points slides the fill along.
private struct Dots: Shape {
    var from: Double
    var to: Double
    let columns: Int
    let rows: Int
    var firstOnly = false

    /// Gap between dots, as a share of the distance from one to the next.
    static let space: CGFloat = 0.365

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { (from, to) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let pitch = rect.width / (CGFloat(columns) - Self.space)
        let size = pitch * (1 - Self.space)
        // Springs can overshoot either end.
        let first = max(Int((from + 0.0001).rounded(.down)), 0)
        let last = min(Int((to - 0.0001).rounded(.up)), columns * rows)
        var path = Path()
        guard first < last else { return path }
        for index in first..<(firstOnly ? first + 1 : last) {
            path.addEllipse(in: CGRect(x: rect.minX + CGFloat(index / rows) * pitch,
                                       y: rect.minY + CGFloat(index % rows) * pitch, width: size, height: size))
        }
        return path
    }
}

extension DotGauge {
    /// One row of ten for a macro. Anything left at all keeps at least one dot lit.
    static func macro(used: Double, lit: Color = Retro.ink, unlit: Color = Retro.soft) -> DotGauge {
        let left = used < 1 ? max((1 - used) * 10, 1).rounded() : 0
        return DotGauge(used: 1 - left / 10, columns: 10, rows: 1, showsMarker: false, lit: lit, unlit: unlit)
    }
}

// MARK: - Building blocks

extension View {
    /// Flat rounded panel.
    func retroCard(fill: Color = Retro.panel, radius: CGFloat = Retro.radius) -> some View {
        background { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill) }
    }
}

/// Buttons squash down a little when pressed, then spring back.
struct RetroPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        configuration.label
            .scaleEffect(isPressed && !reduceMotion ? 0.95 : 1)
            .opacity(isPressed && reduceMotion ? 0.7 : 1)
            .animation(isPressed ? .easeOut(duration: 0.08) : .spring(duration: 0.35, bounce: 0.45), value: isPressed)
    }
}

extension ButtonStyle where Self == RetroPressStyle {
    static var retroPress: RetroPressStyle { RetroPressStyle() }
}
