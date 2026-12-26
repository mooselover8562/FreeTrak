//
//  Theme.swift
//  Calorie
//
//  Dark "mono" look: black canvas, huge numbers, blue rings. The widget mirrors these values.
//

import SwiftUI

enum Theme {
    static let ink = Color(hex: 0x0A0C10)
    static let surface = Color(hex: 0x14181F)
    static let hairline = Color(hex: 0x1E232C)
    static let muted = Color(hex: 0x808A99)

    static let calories = Color(hex: 0x2F7BFF)
    static let protein = Color(hex: 0x5EE3FF)
    static let carbs = Color(hex: 0x6E6BFF)
    /// Carbs indigo is a little dark for small text on ink.
    static let carbsText = Color(hex: 0x8E8BFF)
    static let fat = Color(hex: 0xB9C4FF)
    static let over = Color(hex: 0xFF9F43)

    /// Oversized numbers.
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy) }
    /// Small uppercase labels like PROTEIN or LOG.
    static let label = Font.system(.caption2, design: .monospaced).weight(.semibold)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Macro goals

/// Daily macro targets derived from the calorie goal: protein from body weight,
/// the remaining calories split 55% carbs / 45% fat.
struct MacroGoals: Equatable {
    var protein: Double
    var carbs: Double
    var fat: Double

    static func recommended(calories: Int, weightKg: Double) -> MacroGoals {
        let kcal = Double(max(calories, 0))
        let protein = min(max(weightKg * 1.6, 50), kcal * 0.35 / 4)
        let rest = max(kcal - protein * 4, 0)
        return MacroGoals(protein: protein.rounded(), carbs: (rest * 0.55 / 4).rounded(),
                          fat: (rest * 0.45 / 9).rounded())
    }
}

// MARK: - Rings

struct RingValue {
    var progress: Double
    var color: Color
}

/// Concentric progress rings, outermost first. Past 100% a ring keeps going as a lighter second lap.
struct MacroRings: View {
    let rings: [RingValue]
    var lineWidth: CGFloat = 10
    var spacing: CGFloat = 2.5

    var body: some View {
        ZStack {
            ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                SingleRing(ring: ring, lineWidth: lineWidth)
                    .padding(CGFloat(index) * (lineWidth + spacing) + lineWidth / 2)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct SingleRing: View {
    let ring: RingValue
    let lineWidth: CGFloat

    var body: some View {
        let progress = max(ring.progress, 0)
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        ZStack {
            Circle().stroke(ring.color.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(progress, 1))
                .stroke(ring.color, style: style)
            if progress > 1 {
                Circle()
                    .trim(from: 0, to: min(progress - 1, 1))
                    .stroke(ring.color.mix(with: .white, by: 0.45), style: style)
            }
        }
        .rotationEffect(.degrees(-90))
        .animation(.spring(duration: 0.6), value: progress)
    }
}
