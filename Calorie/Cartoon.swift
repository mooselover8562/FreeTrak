//
//  Cartoon.swift
//  Calorie
//
//  The 1930s cartoon look: color schemes, lettering and wobbly ink outlines.
//  Shared with the widget.
//

import SwiftUI
import CoreText

/// The pictures the front screen rotates through. Each has its own colors.
enum CartoonTheme: Int, CaseIterable {
    case pie, donuts, gumballs, milkshake, orange

    static let storageKey = "cartoonTheme"

    init(index: Int) {
        let count = Self.allCases.count
        self = Self.allCases[((index % count) + count) % count]
    }

    /// Moves to the next picture, so each time the app is opened it shows a different one.
    static func advance() {
        let defaults = UserDefaults.standard
        defaults.set(CartoonTheme(index: defaults.integer(forKey: storageKey) + 1).rawValue, forKey: storageKey)
    }

    /// The picture the widget shows in a given hour. It moves on every hour.
    static func forHour(of date: Date) -> CartoonTheme {
        // Counted in local time, since some time zones are half an hour off.
        let local = date.timeIntervalSinceReferenceDate + Double(TimeZone.current.secondsFromGMT(for: date))
        return CartoonTheme(index: Int(local / 3600))
    }

    /// Sent by the widget when it's tapped, so the app opens on the same picture.
    var url: URL { URL(string: "freetrak://theme/\(rawValue)")! }

    init?(url: URL) {
        guard url.scheme == "freetrak", url.host() == "theme", let index = Int(url.lastPathComponent),
              let theme = CartoonTheme(rawValue: index) else { return nil }
        self = theme
    }

    struct Palette {
        let sky, rays, ground, number, accent, tab, button: Color
        var header = Cartoon.ink
        var buttonIcon = Cartoon.white
    }

    var palette: Palette {
        switch self {
        case .pie:
            Palette(sky: Color(hex: 0xEBCB86), rays: Color(hex: 0xF7E3AF), ground: Color(hex: 0x7FA797),
                    number: Cartoon.red, accent: Cartoon.red, tab: Cartoon.mustard, button: Cartoon.red)
        case .donuts:
            Palette(sky: Color(hex: 0xE7A3A0), rays: Color(hex: 0xF3C6BA), ground: Color(hex: 0xC9B27C),
                    number: Color(hex: 0x8E3B5E), accent: Color(hex: 0x8E3B5E), tab: Color(hex: 0xF0B7B5),
                    button: Color(hex: 0x8E3B5E))
        case .gumballs:
            Palette(sky: Color(hex: 0x8DBBC4), rays: Color(hex: 0xB4D5D3), ground: Color(hex: 0xE3B75A),
                    number: Color(hex: 0xF2B632), accent: Cartoon.red, tab: Color(hex: 0x9CCBD0), button: Cartoon.red)
        case .milkshake:
            Palette(sky: Color(hex: 0xA9CDA9), rays: Color(hex: 0xCFE3BF), ground: Color(hex: 0xE8A08C),
                    number: Color(hex: 0xD9476A), accent: Color(hex: 0xD9476A), tab: Color(hex: 0xBFE0BE),
                    button: Color(hex: 0xD9476A))
        case .orange:
            Palette(sky: Color(hex: 0x2D4A63), rays: Color(hex: 0x3B5D78), ground: Color(hex: 0xC9863F),
                    number: Color(hex: 0xF28C28), accent: Color(hex: 0xF4C24F), tab: Color(hex: 0xF4A24A),
                    button: Color(hex: 0xF28C28), header: Color(hex: 0xFFF0CF), buttonIcon: Cartoon.ink)
        }
    }

    /// Dark skies need a light status bar.
    var statusBarScheme: ColorScheme { self == .orange ? .dark : .light }
}

enum Cartoon {
    static let ink = Color(hex: 0x2B1A12)
    static let cream = Color(hex: 0xF6E7C4)
    static let white = Color(hex: 0xFFF9E8)
    static let red = Color(hex: 0xC43D2B)
    static let green = Color(hex: 0x3E7F4F)
    /// Calendar days: goal met, and everything else.
    static let metBlue = Color(hex: 0x2F6DB5)
    static let missedGray = Color(hex: 0xB3A897)
    static let mustard = Color(hex: 0xE3A535)

    /// Chunky lettering for labels and buttons.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Ranchers-Regular", size: size, relativeTo: style)
    }

    /// Hand-lettered script for dates and units.
    static func script(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "OleoScript-Bold" : "OleoScript-Regular", size: size, relativeTo: style)
    }

    /// Makes the bundled fonts available. Call once at launch.
    static func registerFonts() {
        for name in ["Ranchers-Regular", "OleoScript-Regular", "OleoScript-Bold"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

// MARK: - Ink

extension Path {
    /// Shapes from SVG path data. Supports M, L, H, V, C, Q, T and Z, absolute or relative.
    init(svg: String) {
        self.init()
        let scanner = Scanner(string: svg)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,\n")
        let letters = CharacterSet(charactersIn: "MLHVCQTZmlhvcqtz")
        var point = CGPoint.zero, start = CGPoint.zero, control = CGPoint.zero
        var command: Character = "M"

        func number() -> CGFloat { CGFloat(scanner.scanDouble() ?? 0) }
        func next(_ relative: Bool) -> CGPoint {
            let x = number(), y = number()
            return relative ? CGPoint(x: point.x + x, y: point.y + y) : CGPoint(x: x, y: y)
        }

        while !scanner.isAtEnd {
            if let letter = scanner.scanCharacters(from: letters)?.last { command = letter }
            let relative = command.isLowercase
            let before = scanner.currentIndex
            switch command.uppercased() {
            case "M":
                point = next(relative)
                start = point
                move(to: point)
                command = relative ? "l" : "L"
            case "L":
                point = next(relative)
                addLine(to: point)
            case "H":
                point.x = number() + (relative ? point.x : 0)
                addLine(to: point)
            case "V":
                point.y = number() + (relative ? point.y : 0)
                addLine(to: point)
            case "C":
                let first = next(relative), second = next(relative)
                point = next(relative)
                addCurve(to: point, control1: first, control2: second)
            case "Q":
                control = next(relative)
                point = next(relative)
                addQuadCurve(to: point, control: control)
            case "T":
                control = CGPoint(x: 2 * point.x - control.x, y: 2 * point.y - control.y)
                point = next(relative)
                addQuadCurve(to: point, control: control)
            default:
                closeSubpath()
                point = start
                continue
            }
            // Malformed data: stop instead of looping forever.
            if scanner.currentIndex == before { break }
        }
    }

    static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { oval(x, y, r, r) }

    static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    /// The same shape with slightly unsteady edges, as if inked by hand.
    func wobbled(_ amount: CGFloat = 0.7) -> Path {
        func shift(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x + amount * (0.9 * sin(p.y * 0.075 + p.x * 0.02) + 0.6 * sin(p.y * 0.16 + 1.7)),
                    y: p.y + amount * (0.9 * sin(p.x * 0.07 + 2.1) + 0.6 * sin(p.x * 0.15 + p.y * 0.03)))
        }
        func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        var result = Path()
        var last = CGPoint.zero, start = CGPoint.zero

        /// Splits a curve into short curves and shifts each one's points. Real curves stay smooth where
        /// lots of tiny straight lines would draw with jagged edges.
        func curve(to end: CGPoint, _ first: CGPoint, _ second: CGPoint) {
            var p0 = last, p1 = first, p2 = second
            let length = hypot(p1.x - p0.x, p1.y - p0.y) + hypot(p2.x - p1.x, p2.y - p1.y) + hypot(end.x - p2.x, end.y - p2.y)
            let pieces = max(1, min(24, Int((length / 14).rounded())))
            for remaining in stride(from: pieces, to: 1, by: -1) {
                let t = 1 / CGFloat(remaining)
                let a = mix(p0, p1, t), b = mix(p1, p2, t), c = mix(p2, end, t)
                let d = mix(a, b, t), e = mix(b, c, t), split = mix(d, e, t)
                result.addCurve(to: shift(split), control1: shift(a), control2: shift(d))
                (p0, p1, p2) = (split, e, c)
            }
            result.addCurve(to: shift(end), control1: shift(p1), control2: shift(p2))
            last = end
        }
        func line(to end: CGPoint) {
            curve(to: end, mix(last, end, 1 / 3), mix(last, end, 2 / 3))
        }

        forEach { element in
            switch element {
            case .move(let to):
                result.move(to: shift(to))
                last = to
                start = to
            case .line(let to):
                line(to: to)
            case .quadCurve(let to, let control):
                curve(to: to, mix(last, control, 2 / 3), mix(to, control, 2 / 3))
            case .curve(let to, let first, let second):
                curve(to: to, first, second)
            case .closeSubpath:
                if last != start { line(to: start) }
                result.closeSubpath()
                last = start
            }
        }
        return result
    }
}

extension GraphicsContext {
    /// Fills a shape and outlines it in ink.
    func ink(_ path: Path, _ fill: Color?, width: CGFloat = 4) {
        let shape = path.wobbled()
        if let fill { self.fill(shape, with: .color(fill)) }
        if width > 0 {
            stroke(shape, with: .color(Cartoon.ink), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

    /// A plain brush stroke with no outline.
    func brush(_ path: Path, _ color: Color, width: CGFloat, dash: [CGFloat] = []) {
        stroke(path.wobbled(), with: .color(color),
               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash))
    }

    func ink(_ svg: String, _ fill: Color?, width: CGFloat = 4) { ink(Path(svg: svg), fill, width: width) }
    func brush(_ svg: String, _ color: Color, width: CGFloat) { brush(Path(svg: svg), color, width: width) }
}

/// Big outlined numbers with a hard shadow, drawn from the font's own shapes. Shrinks to fit.
struct InkNumber: View {
    let text: String
    let color: Color
    var size: CGFloat = 112
    var outline: CGFloat = 9

    var body: some View {
        Canvas { context, canvas in
            let glyphs = Self.path(text, size: size, tracking: 6)
            let bounds = glyphs.boundingRect
            guard bounds.width > 0 else { return }
            // Thin outlines, as in the widget, get a shallower shadow and less room around them.
            let depth = min(outline / 7, 1)
            let scale = min((canvas.width - 20 * depth) / bounds.width, (canvas.height - 18 * depth) / bounds.height)
            let place = CGAffineTransform(translationX: -bounds.midX, y: -bounds.midY)
                .concatenating(CGAffineTransform(scaleX: scale, y: scale))
                .concatenating(CGAffineTransform(translationX: canvas.width / 2 - 2 * depth, y: canvas.height / 2 - 3 * depth))
            let shape = glyphs.applying(place).wobbled()
            let outline = StrokeStyle(lineWidth: outline, lineJoin: .round)
            let shadow = shape.offsetBy(dx: 4 * depth, dy: 6 * depth)
            context.stroke(shadow, with: .color(Cartoon.ink), style: outline)
            context.fill(shadow, with: .color(Cartoon.ink))
            context.stroke(shape, with: .color(Cartoon.ink), style: outline)
            context.fill(shape, with: .color(color))
        }
    }

    private static func path(_ text: String, size: CGFloat, tracking: CGFloat) -> Path {
        let font = CTFontCreateWithName("Ranchers-Regular" as CFString, size, nil)
        let string = NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTKernAttributeName as String): tracking,
        ])
        var result = Path()
        for run in CTLineGetGlyphRuns(CTLineCreateWithAttributedString(string)) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            // Characters missing from the font come from a fallback, so use the run's own font.
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font
            for (glyph, position) in zip(glyphs, positions) {
                guard let shape = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue }
                result.addPath(Path(shape), transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: position.x, ty: 0))
            }
        }
        return result
    }
}

// MARK: - Building blocks

/// Cream card with an ink border and a hard shadow.
struct CartoonCard: ViewModifier {
    var fill = Cartoon.cream
    var radius: CGFloat = 16

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                shape.fill(Cartoon.ink).offset(x: 3, y: 4)
                shape.fill(fill)
                shape.strokeBorder(Cartoon.ink, lineWidth: 3)
            }
    }
}

extension View {
    func cartoonCard(fill: Color = Cartoon.cream, radius: CGFloat = 16) -> some View {
        modifier(CartoonCard(fill: fill, radius: radius))
    }
}

/// Buttons squash down a little when pressed, then spring back.
struct CartoonPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        configuration.label
            .scaleEffect(isPressed && !reduceMotion ? 0.95 : 1)
            .offset(y: isPressed && !reduceMotion ? 2 : 0)
            .opacity(isPressed && reduceMotion ? 0.7 : 1)
            .animation(isPressed ? .easeOut(duration: 0.08) : .spring(duration: 0.35, bounce: 0.45), value: isPressed)
    }
}

extension ButtonStyle where Self == CartoonPressStyle {
    static var cartoonPress: CartoonPressStyle { CartoonPressStyle() }
}

extension EnvironmentValues {
    /// False while a page is completely off to the side, so it can stop animating.
    @Entry var isPageVisible = true
}

/// Sunburst behind everything. Its rays turn slowly unless paused or Reduce Motion is on.
struct Sunburst: View {
    let palette: CartoonTheme.Palette
    var isPaused = false
    @Environment(\.isPageVisible) private var isPageVisible
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seconds to turn by one ray, after which the picture repeats.
    private static let period = 14.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isPaused || !isPageVisible || reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let turn = time.truncatingRemainder(dividingBy: Self.period) / Self.period
            StillSunburst(palette: palette, offset: reduceMotion ? 0 : turn * .pi / 9)
        }
    }
}

/// The sunburst at one moment. Widgets use it as is.
struct StillSunburst: View {
    let palette: CartoonTheme.Palette
    var offset: CGFloat = 0

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.sky))
            let center = CGPoint(x: size.width / 2, y: size.height * 0.49)
            let reach = hypot(size.width, size.height)
            var rays = Path()
            for index in 0..<18 {
                let angle = CGFloat(index) * .pi / 9 + offset
                rays.move(to: center)
                for edge in [angle, angle + .pi / 18] {
                    rays.addLine(to: CGPoint(x: center.x + reach * cos(edge), y: center.y + reach * sin(edge)))
                }
                rays.closeSubpath()
            }
            context.fill(rays, with: .color(palette.rays))
        }
    }
}

/// A rolling hill with solid ground below it. The crest sits about 30 points below the top.
struct Hill: Shape {
    /// Scales the height of the crest, for small widgets.
    var rise: CGFloat = 1

    func path(in rect: CGRect) -> Path {
        let w = rect.width / 390
        var path = Path()
        path.move(to: CGPoint(x: -20 * w, y: 40 * rise))
        path.addCurve(to: CGPoint(x: 200 * w, y: 28 * rise), control1: CGPoint(x: 60 * w, y: 0), control2: CGPoint(x: 130 * w, y: 18 * rise))
        path.addCurve(to: CGPoint(x: 410 * w, y: 24 * rise), control1: CGPoint(x: 280 * w, y: 38 * rise), control2: CGPoint(x: 340 * w, y: 6 * rise))
        path.addLine(to: CGPoint(x: 410 * w, y: rect.height))
        path.addLine(to: CGPoint(x: -20 * w, y: rect.height))
        path.closeSubpath()
        return path
    }
}
