//
//  Clean.swift
//  Calorie
//
//  The app's look: black and white cards, with one color for each macro.
//  Shared with the widget.
//

import SwiftUI

enum Clean {
    static let body = Color(light: 0xF6F6F8, dark: 0x000000)
    static let panel = Color(light: 0xFFFFFF, dark: 0x161618)
    static let ink = Color(light: 0x0B0B0D, dark: 0xFFFFFF)
    static let dim = Color(light: 0x6A6A73, dark: 0x98989F)
    /// Empty tracks, dividers, chips and icon circles.
    static let soft = Color(light: 0xECECF0, dark: 0x2C2C30)
    /// The current choice, where it sits on a soft track.
    static let raised = Color(light: 0xFFFFFF, dark: 0x4A4A50)
    /// Switches that are off, which need to stand out more than other tracks.
    static let off = Color(light: 0xD3D3DA, dark: 0x3E3E44)

    /// Main buttons, and the lettering on them.
    static let primary = Color(light: 0x0B0B0D, dark: 0xFFFFFF)
    static let onPrimary = Color(light: 0xFFFFFF, dark: 0x000000)

    static let protein = Color(light: 0xE25C56, dark: 0xFF7A73)
    static let carbs = Color(light: 0xDF8F3A, dark: 0xF5A852)
    static let fat = Color(light: 0x4A83EA, dark: 0x6EA0FF)

    /// Over the goal, errors and deleting.
    static let alert = Color(light: 0xCF332C, dark: 0xFF7A73)
    static let green = Color(light: 0x23803F, dark: 0x6FD08C)

    /// Calendar days: goal met, and everything else.
    static let metBlue = Color(hex: 0x3B76E0)
    static let missedGray = Color(light: 0xE2E2E8, dark: 0x36363B)

    /// Side margin of every screen, and the gap between cards.
    static let margin: CGFloat = 20
    static let gap: CGFloat = 10
    static let radius: CGFloat = 24

    static let finePrint = Font.system(.footnote)
    /// For keys and model names, where letters like I and l must look different.
    static let code = Font.system(.subheadline, design: .monospaced, weight: .medium)
}

extension Color {
    /// Follows the phone's light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
    }
}

// MARK: - Gauges

/// Bar that fills as the day's calories are eaten.
struct CalorieBar: View {
    /// Share of the goal eaten.
    let used: Double
    var fill = Clean.ink
    var track = Clean.soft
    var height: CGFloat = 12

    var body: some View {
        Capsule().fill(track)
            .overlay {
                GeometryReader { bar in
                    Capsule().fill(fill)
                        // Never thinner than a dot, so a small amount still shows as a round end.
                        .frame(width: used > 0 ? max(bar.size.width * min(used, 1), height) : 0)
                }
            }
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

/// Small ring that fills as a macro is eaten.
struct MacroRing: View {
    let used: Double
    let color: Color
    var track = Clean.soft
    var lineWidth: CGFloat = 4.5

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: min(max(used, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: used > 0 ? .round : .butt))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - Building blocks

extension View {
    /// Rounded card with a soft shadow. The shadow disappears by itself on black.
    func cleanCard(fill: Color = Clean.panel, radius: CGFloat = Clean.radius, hasShadow: Bool = true) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                .shadow(color: .black.opacity(hasShadow ? 0.055 : 0), radius: 9, y: 5)
        }
    }
}

/// Buttons squash down a little when pressed, then spring back.
struct CleanPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        configuration.label
            .scaleEffect(isPressed && !reduceMotion ? 0.95 : 1)
            .opacity(isPressed && reduceMotion ? 0.7 : 1)
            .animation(isPressed ? .easeOut(duration: 0.08) : .spring(duration: 0.35, bounce: 0.45), value: isPressed)
    }
}

extension ButtonStyle where Self == CleanPressStyle {
    static var cleanPress: CleanPressStyle { CleanPressStyle() }
}
