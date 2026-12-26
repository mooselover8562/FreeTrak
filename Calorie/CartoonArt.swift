//
//  CartoonArt.swift
//  Calorie
//
//  The front screen's pictures. Each one shows how much of the day's calories is left.
//

import SwiftUI

/// One picture, drawn to match `left`: 1 is a full day ahead, 0 is nothing left.
struct CartoonArt: View, Animatable {
    let theme: CartoonTheme
    var left: Double

    var animatableData: Double {
        get { left }
        set { left = newValue }
    }

    /// The part of the 390-point-wide design each picture is drawn in.
    static let frame = CGRect(x: 32, y: 230, width: 326, height: 382)
    private static let center = CGPoint(x: 195, y: 412)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.frame.width, size.height / Self.frame.height)
            context.translateBy(x: (size.width - Self.frame.width * scale) / 2, y: size.height - Self.frame.height * scale)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -Self.frame.minX, y: -Self.frame.minY)
            let amount = min(max(left, 0), 1)
            switch theme {
            case .pie: pie(context, amount)
            case .donuts: donuts(context, amount)
            case .gumballs: gumballs(context, amount)
            case .milkshake: milkshake(context, amount)
            case .orange: orange(context, amount)
            }
        }
    }

    /// A point at an angle measured clockwise from the top.
    private func polar(_ radius: CGFloat, _ angle: CGFloat, _ center: CGPoint = Self.center) -> CGPoint {
        CGPoint(x: center.x + radius * sin(angle), y: center.y - radius * cos(angle))
    }

    private func groundShadow(_ context: GraphicsContext) {
        context.fill(.oval(200, 604, 112, 7), with: .color(Cartoon.ink.opacity(0.3)))
    }

    // MARK: Pie

    private func pie(_ context: GraphicsContext, _ amount: Double) {
        let c = Self.center
        context.ink(.circle(c.x, c.y, 154), Color(hex: 0xB9C3BC))
        context.ink(.circle(c.x, c.y, 126), Color(hex: 0xD9DED2), width: 3)
        context.brush("M92 446Q102 484 138 504", Cartoon.white, width: 8)
        for (x, y, r) in [(126, 452, 4), (150, 494, 3.5), (240, 484, 5), (282, 440, 3.5), (206, 516, 3), (196, 458, 3), (258, 512, 2.5), (170, 340, 4), (238, 330, 3)] as [(CGFloat, CGFloat, CGFloat)] {
            context.fill(.circle(x, y, r), with: .color(Color(hex: 0xB9772F)))
        }
        guard amount > 0.004 else { return }

        let half = .pi * CGFloat(amount)
        func slice(_ radius: CGFloat) -> Path {
            guard amount < 0.996 else { return .circle(c.x, c.y, radius) }
            var path = Path()
            path.move(to: c)
            let steps = max(4, Int(half * 2 * radius / 7))
            for step in 0...steps {
                path.addLine(to: polar(radius, -half + 2 * half * CGFloat(step) / CGFloat(steps)))
            }
            path.closeSubpath()
            return path
        }

        context.ink(slice(138), Cartoon.red)
        context.drawLayer { layer in
            layer.clip(to: slice(122).wobbled())
            var lattice = Path()
            for index in 0..<16 {
                let offset = CGFloat(index) * 38 - 300
                lattice.move(to: CGPoint(x: c.x + offset, y: c.y - 150))
                lattice.addLine(to: CGPoint(x: c.x + offset + 280, y: c.y + 150))
                lattice.move(to: CGPoint(x: c.x - offset, y: c.y - 150))
                lattice.addLine(to: CGPoint(x: c.x - offset - 280, y: c.y + 150))
            }
            layer.brush(lattice, Cartoon.ink, width: 20)
            layer.brush(lattice, Cartoon.mustard, width: 13)
        }
        context.ink(slice(122), nil)

        let inset: CGFloat = amount < 0.996 ? min(0.08, half * 0.5) : 0
        let span = 2 * (half - inset)
        let count = max(1, Int(span / 0.16))
        for index in 0...count {
            let p = polar(136, -half + inset + span * CGFloat(index) / CGFloat(count))
            context.ink(.circle(p.x, p.y, 14), Cartoon.mustard, width: 3)
        }
    }

    // MARK: Donuts

    private func donuts(_ context: GraphicsContext, _ amount: Double) {
        let paper = Color(hex: 0xFBEFD6)
        context.ink("M52 262H338L326 246H64Z", paper)
        context.ink("M46 262H344V574H46Z", Color(hex: 0xE9A0A6))
        context.ink("M58 274H332V562H58Z", paper, width: 3)

        let icings: [UInt32] = [0xD9476A, 0x6B3A26, 0xF6D27A, 0x8EC7B8]
        for index in 0..<12 {
            let x = 104 + CGFloat(index % 3) * 91, y = 309 + CGFloat(index / 3) * 72.5
            // Eaten from the top of the box down, with the last one part-eaten.
            let share = min(max(amount * 12 - Double(11 - index), 0), 1)
            let middle = CGPoint(x: x, y: y)

            if share < 0.98 {
                context.fill(.oval(x, y, 30, 27), with: .color(Color(hex: 0xEBD9B4)))
                context.brush(.oval(x, y, 30, 27), Color(hex: 0xB79C72), width: 2.5, dash: [5, 7])
                for crumb in 0..<4 {
                    let p = polar(CGFloat(6 + crumb * 4), CGFloat(index * 2 + crumb * 5), middle)
                    context.fill(.circle(p.x, p.y, crumb.isMultiple(of: 2) ? 2.8 : 2), with: .color(Color(hex: 0xB9772F)))
                }
            }
            guard share > 0.02 else { continue }

            context.drawLayer { layer in
                if share < 0.98 {
                    var kept = Path()
                    kept.move(to: middle)
                    for step in 0...24 { kept.addLine(to: polar(40, 2 * .pi * CGFloat(share) * CGFloat(step) / 24, middle)) }
                    kept.closeSubpath()
                    layer.clip(to: kept.wobbled())
                }
                layer.ink(.circle(x, y, 33), Color(hex: 0xD99A4E), width: 3)
                var icing = Path()
                for step in 0..<36 {
                    let p = polar(28 + 1.8 * sin(CGFloat(step) * 0.9), CGFloat(step) * .pi / 18, middle)
                    if step == 0 { icing.move(to: p) } else { icing.addLine(to: p) }
                }
                icing.closeSubpath()
                let color = icings[index % icings.count]
                layer.ink(icing, Color(hex: color), width: 2.5)
                for sprinkle in 0..<11 {
                    let p = polar(sprinkle.isMultiple(of: 2) ? 22.5 : 18.5, CGFloat(sprinkle) * 2 * .pi / 11, middle)
                    let tilt = CGFloat(sprinkle * 7 + index)
                    var dash = Path()
                    dash.move(to: CGPoint(x: p.x - 3 * cos(tilt), y: p.y - 3 * sin(tilt)))
                    dash.addLine(to: CGPoint(x: p.x + 3 * cos(tilt), y: p.y + 3 * sin(tilt)))
                    layer.brush(dash, color == 0xF6D27A ? Cartoon.red : Cartoon.white, width: 3)
                }
                layer.ink(.circle(x, y, 10), paper, width: 3)
            }
        }
    }

    // MARK: Gumballs

    /// Every spot a gumball can sit, bottom row first.
    private static let gumballSpots: [CGPoint] = {
        var spots: [CGPoint] = []
        var y: CGFloat = 459
        while y > 272 {
            let half = sqrt(max(0, 92 * 92 - (y - 366) * (y - 366)))
            let count = Int(half * 2 / 27) + 1
            for index in 0..<count {
                let x = 195 + (CGFloat(index) - CGFloat(count - 1) / 2) * 27
                spots.append(CGPoint(x: x, y: y + 2 * sin(x)))
            }
            y -= 23.5
        }
        return spots
    }()

    private func gumballs(_ context: GraphicsContext, _ amount: Double) {
        let gold = Color(hex: 0xF2B632)
        groundShadow(context)
        context.ink("M150 476H240L268 592H122Z", Cartoon.red)
        context.ink("M112 588H278Q286 590 286 598V605H104V598Q104 590 112 588Z", Cartoon.mustard)
        context.ink(.circle(195, 366, 108), Color(hex: 0xE8F1E4))

        let colors: [UInt32] = [0xD8432F, 0xF2B632, 0xF7EFD9, 0x3E8E7E, 0xE98AA0, 0xE9762B]
        let shown = amount > 0 ? max(1, Int((amount * Double(Self.gumballSpots.count)).rounded())) : 0
        for (index, spot) in Self.gumballSpots.prefix(shown).enumerated() {
            context.ink(.circle(spot.x, spot.y, 13), Color(hex: colors[(index * 7 + index / 4) % colors.count]), width: 3)
            context.brush("M\(spot.x - 6) \(spot.y - 2)q1 -5 5 -6", Cartoon.white, width: 3)
        }

        context.brush("M112 340Q122 308 150 294", .white, width: 9)
        context.ink("M140 470H250L256 488H134Z", Cartoon.mustard)
        context.ink("M146 264Q150 242 195 242Q240 242 244 264Z", Cartoon.red)
        context.ink(.circle(195, 241, 8), Cartoon.mustard, width: 3)
        context.ink(.circle(195, 520, 19), Cartoon.cream)
        context.brush("M184 520H206", Cartoon.ink, width: 8)
        context.fill(Path(svg: "M176 590V566Q176 552 195 552Q214 552 214 566V590Z").wobbled(), with: .color(Cartoon.ink))
        if amount < 1 { context.ink(.circle(196, 579, 10), gold, width: 3) }
    }

    // MARK: Milkshake

    private func milkshake(_ context: GraphicsContext, _ amount: Double) {
        let glass = Color(hex: 0xDDEBDD), shake = Color(hex: 0xEE8FA0)
        let rim: CGFloat = 286, bottom: CGFloat = 548, full: CGFloat = 334
        func halfWidth(_ y: CGFloat) -> CGFloat { 74 - 30 * (y - rim) / (bottom - rim) }

        // The glass is wider at the top, so find the height that holds this share of the shake.
        var total: CGFloat = 0
        for y in stride(from: full, to: bottom, by: 1) { total += halfWidth(y) * halfWidth(y) }
        var level = bottom, held: CGFloat = 0
        while level > full, held < total * CGFloat(amount) {
            level -= 1
            held += halfWidth(level) * halfWidth(level)
        }
        let width = halfWidth(level)

        groundShadow(context)
        context.ink("M170 560H220L212 580H178Z", glass)
        context.ink("M134 604Q134 580 195 578Q256 580 256 604Z", glass)
        context.ink("M113 286L143 548Q195 574 247 548L277 286Z", Color(hex: 0xEEF5E8))
        if amount < 0.85 {
            context.brush("M126 330q12 8 7 24t6 20", Color(hex: 0xF4B9C0), width: 7)
            context.brush("M262 316q-10 12 -5 24t-5 24", Color(hex: 0xF4B9C0), width: 7)
        }
        if amount > 0.01 {
            context.ink("M\(195 - width) \(level)L151 548Q195 562 239 548L\(195 + width) \(level)Z", shake, width: 3)
        }

        let straw = Path(svg: "M\(195 + width * 0.34) \(min(level + 4, 544))L256 246L284 239")
        context.brush(straw, Cartoon.ink, width: 19)
        context.brush(straw, Cartoon.white, width: 12)
        context.stroke(straw.wobbled(), with: .color(Cartoon.red), style: StrokeStyle(lineWidth: 12, dash: [9, 11]))

        if amount > 0.01 {
            // Whipped cream and cherry float on top, scaled to the width of the glass there.
            var top = context
            top.translateBy(x: 195, y: level)
            top.scaleBy(x: width / 60, y: width / 60)
            top.ink("M-58 8C-62 -20 -45 -26 -37 -20C-35 -46 1 -48 5 -30C19 -40 43 -26 37 -14C51 -12 55 0 58 8Q0 22 -58 8Z", Cartoon.white)
            top.brush("M-35 -4q10 -10 22 -4M1 -14q12 -6 20 4", Cartoon.ink, width: 3)
            top.brush("M-17 -52Q-15 -78 5 -84", Cartoon.ink, width: 4)
            top.ink(.circle(-18, -42, 14), Cartoon.red)
            top.brush("M-26 -45q2 -5 7 -6", Color(hex: 0xFFD9CC), width: 3.5)
        }
        for ribs in [-0.6, -0.2, 0.2, 0.6] as [CGFloat] {
            context.brush("M\(195 + 74 * ribs) 310L\(195 + 44 * ribs) 538", .white.opacity(0.7), width: 4)
        }
        context.ink(Path(roundedRect: CGRect(x: 105, y: 276, width: 180, height: 15), cornerRadius: 7.5), glass)
    }

    // MARK: Orange

    private func orange(_ context: GraphicsContext, _ amount: Double) {
        let c = Self.center, pith = Color(hex: 0xFFF3D3)
        context.ink(.circle(c.x, c.y, 150), Color(hex: 0xE9762B))
        context.ink(.circle(c.x, c.y, 136), pith, width: 3)

        // The segment at the top is eaten last; the others go from the bottom up on both sides.
        for (rank, slot) in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6].enumerated() {
            let share = min(max(amount * 12 - Double(rank), 0), 1)
            let middle = CGFloat(slot) * .pi / 6, half = CGFloat.pi / 12 - 0.07
            var segment = Path()
            segment.move(to: polar(24, middle))
            segment.addLine(to: polar(116, middle - half))
            segment.addQuadCurve(to: polar(116, middle + half), control: polar(136, middle))
            segment.closeSubpath()

            if share < 1 {
                context.fill(segment.wobbled(), with: .color(Color(hex: 0xEBDDB8)))
                context.brush(segment, Color(hex: 0xB79C72), width: 2.5, dash: [6, 7])
            }
            guard share > 0.02 else { continue }
            context.drawLayer { layer in
                if share < 1 { layer.clip(to: .circle(c.x, c.y, 24 + 104 * CGFloat(share))) }
                layer.ink(segment, Color(hex: 0xF59A2F))
                for (radius, turn) in [(92, -0.09), (78, 0.07), (104, 0.06), (60, -0.02)] as [(CGFloat, CGFloat)] {
                    var glint = Path()
                    glint.move(to: polar(radius, middle + turn))
                    glint.addLine(to: polar(radius + 11, middle + turn))
                    layer.brush(glint, Color(hex: 0xFFD27F), width: 5)
                }
            }
        }
        context.brush("M58 462Q72 500 104 523", Color(hex: 0xFFC08A), width: 6)
        context.ink(.circle(c.x, c.y, 9), pith, width: 3)
    }
}

// MARK: - Macro characters

/// The drumstick, toast and butter that stand for protein, carbs and fat.
struct MacroCharacter: View {
    enum Kind { case drumstick, toast, butter }
    let kind: Kind

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 82, size.height / 84)
            context.translateBy(x: (size.width - 80 * scale) / 2, y: size.height - 82 * scale)
            context.scaleBy(x: scale, y: scale)
            switch kind {
            case .drumstick:
                context.brush("M40 54V68", Cartoon.ink, width: 15)
                context.ink(.circle(34, 72, 6), Cartoon.white, width: 3)
                context.ink(.circle(46, 72, 6), Cartoon.white, width: 3)
                context.brush("M40 54V67", Cartoon.white, width: 9)
                context.ink("M40 4C62 4 68 24 63 38C59 52 50 58 40 58C30 58 21 52 17 38C12 24 18 4 40 4Z", Color(hex: 0xC97A3D), width: 3.5)
                face(context, 40, 26)
            case .toast:
                context.ink("M12 73V40C-1 32 3 4 27 4H53C77 4 81 32 68 40V73C68 78 65 80 61 80H19C15 80 12 78 12 73Z", Color(hex: 0x8C4E1E), width: 3)
                context.fill(Path(svg: "M19 70V37C8 31 11 11 28 11H52C69 11 72 31 61 37V70C61 72 60 73 58 73H22C20 73 19 72 19 70Z").wobbled(), with: .color(Color(hex: 0xF3D08B)))
                face(context, 40, 34)
            case .butter:
                context.ink("M8 34L20 20H74L66 34Z", Color(hex: 0xFFF0AE), width: 3.5)
                context.ink("M66 34L74 20V62L66 76Z", Color(hex: 0xD9A32E), width: 3.5)
                context.ink("M8 34H66V76H8Z", Color(hex: 0xF6D262), width: 3.5)
                face(context, 37, 48)
            }
        }
        .accessibilityHidden(true)
    }

    private func face(_ context: GraphicsContext, _ x: CGFloat, _ y: CGFloat) {
        for eye in [x - 9, x + 9] {
            context.ink(.oval(eye, y, 7.7, 11.5), Cartoon.white, width: 3)
            context.fill(.oval(eye, y, 4.2, 7.5), with: .color(Cartoon.ink))
            context.fill(Path(svg: "M\(eye) \(y)L\(eye + 5) \(y - 4)L\(eye + 2) \(y - 9)Z"), with: .color(Cartoon.white))
        }
        context.brush("M\(x - 11) \(y + 16)Q\(x) \(y + 27) \(x + 11) \(y + 16)", Cartoon.ink, width: 3)
    }
}
