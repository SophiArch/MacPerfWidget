// Renders the 1024px app icon. Usage: swift scripts/make_icon.swift icon_1024.png
// then resize into App/Assets.xcassets/AppIcon.appiconset with sips.
import AppKit
func c(_ h: Int, _ a: CGFloat = 1) -> CGColor {
  CGColor(srgbRed: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a)
}
let S = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// macOS icon grid: 824pt body, ~185 corner radius, centered, small drop shadow
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let path = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: c(0x000000, 0.35))
ctx.addPath(path); ctx.setFillColor(c(0x282a36)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState(); ctx.addPath(path); ctx.clip()
let bg = CGGradient(colorsSpace: cs, colors: [c(0x3a3c4e), c(0x1e1f29)] as CFArray, locations: [0,1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
// Gauge
let center = CGPoint(x: 512, y: 430)
let r: CGFloat = 290, w: CGFloat = 78
ctx.setLineCap(.round); ctx.setLineWidth(w)
ctx.setStrokeColor(c(0x44475a))
ctx.addArc(center: center, radius: r, startAngle: .pi, endAngle: 0, clockwise: true); ctx.strokePath()
// colored segments: green -> orange -> red (left to right), drawn as many small steps for a smooth gradient
let stops: [(CGFloat, Int)] = [(0, 0x50fa7b), (0.55, 0xffb86c), (1, 0xff5555)]
func lerp(_ t: CGFloat) -> CGColor {
  var i = 0; while i < stops.count-2 && t > stops[i+1].0 { i += 1 }
  let (t0, a) = stops[i], (t1, b) = stops[i+1]; let u = max(0, min(1, (t - t0)/(t1 - t0)))
  func ch(_ h: Int, _ s: Int) -> CGFloat { CGFloat((h>>s)&255)/255 }
  return CGColor(srgbRed: ch(a,16)+(ch(b,16)-ch(a,16))*u, green: ch(a,8)+(ch(b,8)-ch(a,8))*u, blue: ch(a,0)+(ch(b,0)-ch(a,0))*u, alpha: 1)
}
let fill: CGFloat = 0.72, n = 240
ctx.setLineCap(.butt)
for k in 0..<n {
  let t0 = CGFloat(k)/CGFloat(n)*fill, t1 = CGFloat(k+1)/CGFloat(n)*fill + 0.002
  ctx.setStrokeColor(lerp(t0/1.0))
  ctx.addArc(center: center, radius: r, startAngle: .pi - t0 * .pi, endAngle: .pi - min(t1,fill) * .pi, clockwise: true); ctx.strokePath()
}
// round caps at both ends of the coloured arc
for t in [CGFloat(0), fill] {
  let a = CGFloat.pi - t * .pi
  let p = CGPoint(x: center.x + r*cos(a), y: center.y + r*sin(a))
  ctx.setFillColor(lerp(t)); ctx.fillEllipse(in: CGRect(x: p.x-w/2, y: p.y-w/2, width: w, height: w))
}
// tick marks
ctx.setStrokeColor(c(0x6272a4)); ctx.setLineWidth(10); ctx.setLineCap(.round)
for i in 0...4 {
  let a = CGFloat.pi - CGFloat(i)/4 * .pi
  let r0 = r - w/2 - 34, r1 = r - w/2 - 64
  ctx.move(to: CGPoint(x: center.x + r0*cos(a), y: center.y + r0*sin(a)))
  ctx.addLine(to: CGPoint(x: center.x + r1*cos(a), y: center.y + r1*sin(a))); ctx.strokePath()
}
// needle
let na = CGFloat.pi - fill * .pi
let tip = CGPoint(x: center.x + (r - 70)*cos(na), y: center.y + (r - 70)*sin(na))
ctx.setStrokeColor(c(0xf8f8f2)); ctx.setLineWidth(26); ctx.setLineCap(.round)
ctx.move(to: center); ctx.addLine(to: tip); ctx.strokePath()
ctx.setFillColor(c(0xbd93f9)); ctx.fillEllipse(in: CGRect(x: center.x-48, y: center.y-48, width: 96, height: 96))
ctx.setFillColor(c(0x282a36)); ctx.fillEllipse(in: CGRect(x: center.x-18, y: center.y-18, width: 36, height: 36))
// three mini bars below (CPU / Mem / Disk)
let bars: [(CGFloat, Int)] = [(0.45, 0x8be9fd), (0.7, 0xbd93f9), (0.3, 0xff79c6)]
let bx: CGFloat = 262, bw: CGFloat = 500, bh: CGFloat = 30, gap: CGFloat = 22
for (i, (v, col)) in bars.enumerated() {
  let y = 300 - CGFloat(i)*(bh+gap) - 20
  ctx.setFillColor(c(0x44475a)); ctx.addPath(CGPath(roundedRect: CGRect(x: bx, y: y, width: bw, height: bh), cornerWidth: bh/2, cornerHeight: bh/2, transform: nil)); ctx.fillPath()
  ctx.setFillColor(c(col)); ctx.addPath(CGPath(roundedRect: CGRect(x: bx, y: y, width: bw*v, height: bh), cornerWidth: bh/2, cornerHeight: bh/2, transform: nil)); ctx.fillPath()
}
ctx.restoreGState()
// subtle inner border
ctx.addPath(path); ctx.setStrokeColor(c(0xffffff, 0.08)); ctx.setLineWidth(3); ctx.strokePath()
let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
