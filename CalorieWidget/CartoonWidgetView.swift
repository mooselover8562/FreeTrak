//
//  CartoonWidgetView.swift
//  CalorieWidget
//
//  The home screen widgets, drawn with the same art as the app's front screen.
//

import WidgetKit
import SwiftUI

struct CartoonWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: CalorieEntry

    /// Tinted and clear home screens drop the colors and backdrop, so the lettering turns plain.
    private var isFullColor: Bool { renderingMode == .fullColor }
    private var palette: CartoonTheme.Palette { entry.theme.palette }

    /// How far down the hill starts, as a share of the widget's height.
    private var horizon: CGFloat {
        switch family {
        case .systemMedium: 0.56
        case .systemLarge: 0.64
        default: 0.76
        }
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            case .systemLarge: large
            default: small
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(isFullColor ? Cartoon.ink : .white)
        // The layout is a fixed picture, so its lettering keeps one size.
        .dynamicTypeSize(.large)
        .containerBackground(for: .widget) {
            WidgetBackdrop(palette: palette, horizon: horizon, rise: family == .systemLarge ? 0.8 : 0.45)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilitySummary)
    }

    // MARK: Sizes

    private var small: some View {
        countAboveArt(height: 60, gap: 8, outline: 5, sign: 12)
            .padding(.bottom, 10)
            .padding(.horizontal, 10)
    }

    private var medium: some View {
        HStack(spacing: 10) {
            art.frame(width: 118)
                .padding(.top, 11)
            VStack(spacing: 0) {
                count(height: 64, outline: 5, sign: 12)
                    .frame(maxHeight: .infinity)
                macros(character: 32, label: 12, spacing: 12, showsGrams: false)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 11)
    }

    private var large: some View {
        VStack(spacing: 4) {
            countAboveArt(height: 92, gap: 14, outline: 7, sign: 16)
            macros(character: 48, label: 15, spacing: 20, showsGrams: true)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }

    // MARK: Pieces

    /// The picture with the count centered between the widget's top edge and the top of the drawing.
    private func countAboveArt(height: CGFloat, gap: CGFloat, outline: CGFloat, sign: CGFloat) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            let artHeight = max(size.height - height - gap * 2, 1)
            // Some drawings start lower in their frame than others.
            let scale = min(size.width / CartoonArt.frame.width, artHeight / CartoonArt.frame.height)
            let space = size.height - scale * (CartoonArt.frame.maxY - entry.theme.artTop)
            art.frame(height: artHeight)
                .frame(maxHeight: .infinity, alignment: .bottom)
            count(height: height, outline: outline, sign: sign)
                .frame(width: size.width, height: space)
        }
    }

    /// Just the number while there are calories left. Over the goal, a sign says so.
    private func count(height: CGFloat, outline: CGFloat, sign: CGFloat) -> some View {
        let text = abs(entry.remaining).formatted()
        let height = entry.isOver ? height - sign * 1.2 : height
        return VStack(spacing: -3) {
            if isFullColor {
                InkNumber(text: text, color: entry.isOver ? Cartoon.red : palette.number, outline: outline)
                    .frame(height: height)
            } else {
                Text(text)
                    .font(Cartoon.display(height * 0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(height: height)
                    .widgetAccentable()
            }
            if entry.isOver {
                Text("Calories over")
                    .font(Cartoon.display(sign))
                    .kerning(0.5)
                    .foregroundStyle(Cartoon.white)
                    .padding(.horizontal, isFullColor ? sign * 0.6 : 0)
                    .padding(.vertical, isFullColor ? 1.5 : 0)
                    .background {
                        if isFullColor {
                            RoundedRectangle(cornerRadius: 4).fill(Cartoon.red)
                            RoundedRectangle(cornerRadius: 4).strokeBorder(Cartoon.ink, lineWidth: 2)
                        }
                    }
                    .rotationEffect(.degrees(isFullColor ? -2 : 0))
            }
        }
    }

    private var art: some View {
        GeometryReader { geometry in
            Picture(size: geometry.size, isFullColor: isFullColor) { CartoonArt(theme: entry.theme, left: entry.left) }
        }
    }

    private func macros(character: CGFloat, label: CGFloat, spacing: CGFloat, showsGrams: Bool) -> some View {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(entry.macros) { macro in
                VStack(spacing: 0) {
                    Picture(size: CGSize(width: character, height: character), isFullColor: isFullColor) {
                        MacroCharacter(kind: macro.kind)
                    }
                    MacroBar(share: macro.share, color: palette.accent, isFullColor: isFullColor)
                        .frame(height: showsGrams ? 11 : 8)
                        .padding(.top, 3)
                    Text(macro.name)
                        .font(Cartoon.display(label))
                        .kerning(0.3)
                        .padding(.top, 2)
                    if showsGrams {
                        Text(macro.caption).font(Cartoon.script(label - 2))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Art at a set size. Tinted home screens flatten drawings to solid shapes but leave images alone,
/// so there it's turned into an image first.
private struct Picture<Art: View>: View {
    @Environment(\.displayScale) private var displayScale
    let size: CGSize
    let isFullColor: Bool
    @ViewBuilder let art: Art

    var body: some View {
        if isFullColor {
            art.frame(width: size.width, height: size.height)
        } else if let image = rendered {
            Image(uiImage: image).widgetAccentedRenderingMode(.fullColor)
        }
    }

    private var rendered: UIImage? {
        let renderer = ImageRenderer(content: art.frame(width: size.width, height: size.height))
        renderer.scale = displayScale
        return renderer.uiImage
    }
}

private struct MacroBar: View {
    let share: Double
    let color: Color
    let isFullColor: Bool

    var body: some View {
        GeometryReader { bar in
            ZStack(alignment: .leading) {
                Capsule().fill(isFullColor ? Cartoon.cream : .white.opacity(0.25))
                Rectangle().fill(isFullColor ? color : .white)
                    .overlay(alignment: .trailing) {
                        if isFullColor && share > 0.02 && share < 1 { Cartoon.ink.frame(width: 2) }
                    }
                    .frame(width: bar.size.width * share)
            }
            .clipShape(.capsule)
            .overlay { if isFullColor { Capsule().strokeBorder(Cartoon.ink, lineWidth: 2) } }
        }
    }
}

/// Sunburst, hill and aged paper, as behind the app's front screen.
private struct WidgetBackdrop: View {
    let palette: CartoonTheme.Palette
    let horizon: CGFloat
    let rise: CGFloat

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .top) {
                StillSunburst(palette: palette)
                Hill(rise: rise)
                    .fill(palette.ground)
                    .stroke(Cartoon.ink, lineWidth: 3)
                    .frame(height: size.height * (1 - horizon) + 40)
                    .offset(y: size.height * horizon)
                Image("Paper").resizable().scaledToFill().frame(width: size.width, height: size.height).opacity(0.9)
                RadialGradient(colors: [.clear, Cartoon.ink.opacity(0.28)], center: .center,
                               startRadius: size.width * 0.4, endRadius: size.width * 0.85)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
    }
}

private extension CartoonTheme {
    /// Where each drawing's topmost line sits, in the design's coordinates.
    var artTop: CGFloat {
        switch self {
        case .pie: 256
        case .donuts: 244
        case .gumballs: 231
        case .milkshake: 230
        case .orange: 260
        }
    }
}

// MARK: - Macros

struct WidgetMacro: Identifiable {
    let name: String
    let kind: MacroCharacter.Kind
    let eaten: Double
    let goal: Double
    var id: String { name }
    var share: Double { goal > 0 ? min(max(eaten / goal, 0), 1) : 0 }
    var caption: String {
        let grams = Int(goal.rounded()) - Int(eaten.rounded())
        return grams >= 0 ? "\(grams) g left" : "\(-grams) g over"
    }
}

extension CalorieEntry {
    var macros: [WidgetMacro] {
        // Totals saved by early versions have no macro goals.
        let kcal = Double(max(snapshot.goal, 1))
        return [
            WidgetMacro(name: "Protein", kind: .drumstick, eaten: snapshot.protein,
                        goal: snapshot.proteinGoal ?? kcal * 0.25 / 4),
            WidgetMacro(name: "Carbs", kind: .toast, eaten: snapshot.carbs, goal: snapshot.carbsGoal ?? kcal * 0.45 / 4),
            WidgetMacro(name: "Fat", kind: .butter, eaten: snapshot.fat, goal: snapshot.fatGoal ?? kcal * 0.30 / 9),
        ]
    }
}
