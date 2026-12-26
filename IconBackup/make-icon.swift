import AppKit
func c(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a)
}
// variant: light (default), dark, tinted (grayscale on black)
func render(_ variant: String, _ path: String) {
  let S = 1024
  let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let cs = CGColorSpace(name: CGColorSpace.sRGB)!
  if variant == "tinted" {
    ctx.setFillColor(c(0x000000)); ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
  } else {
    let top: UInt32 = variant == "dark" ? 0x0A0C10 : 0x1A2030
    let bot: UInt32 = variant == "dark" ? 0x000000 : 0x0A0C10
    let g = CGGradient(colorsSpace: cs, colors: [c(top), c(bot)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: S), end: CGPoint(x: 0, y: 0), options: [])
    // soft blue glow behind rings
    let glow = CGGradient(colorsSpace: cs, colors: [c(0x2F7BFF, 0.28), c(0x2F7BFF, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 512), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 470, options: [])
  }
  let center = CGPoint(x: 512, y: 512)
  let lw: CGFloat = 64, gap: CGFloat = 18
  let rings: [(UInt32, CGFloat)] = [(0x2F7BFF, 0.78), (0x5EE3FF, 0.62), (0x6E6BFF, 0.84), (0xB9C4FF, 0.66)]
  var r: CGFloat = 330
  for (i, (hex, p)) in rings.enumerated() {
    let gray: CGFloat = [1.0, 0.85, 0.7, 0.55][i]
    let col = variant == "tinted" ? CGColor(gray: gray, alpha: 1) : c(hex)
    ctx.setLineWidth(lw); ctx.setLineCap(.round)
    ctx.setStrokeColor(col.copy(alpha: variant == "tinted" ? 0.18 : 0.2)!)
    ctx.addArc(center: center, radius: r, startAngle: 0, endAngle: .pi*2, clockwise: false); ctx.strokePath()
    ctx.setStrokeColor(col)
    let start = CGFloat.pi/2
    ctx.addArc(center: center, radius: r, startAngle: start, endAngle: start - .pi*2*p, clockwise: true); ctx.strokePath()
    r -= lw + gap
  }
  let img = ctx.makeImage()!
  let rep = NSBitmapImageRep(cgImage: img)
  try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
render("light", "AppIcon.png"); render("dark", "AppIcon-Dark.png"); render("tinted", "AppIcon-Tinted.png")
