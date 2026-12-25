// Draws the app icon. Run: swift icon.swift out.png
import AppKit
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func rgb(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: a)
}
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
tile.addClip()
NSGradient(colors: [rgb(255, 163, 102), rgb(190, 82, 150), rgb(42, 40, 110)])!.draw(in: tile.bounds, angle: 90)
func hill(_ color: NSColor, _ left: CGFloat, _ c1: NSPoint, _ c2: NSPoint, _ right: CGFloat) {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: 100, y: left))
    p.curve(to: NSPoint(x: 924, y: right), controlPoint1: c1, controlPoint2: c2)
    p.line(to: NSPoint(x: 924, y: 100)); p.line(to: NSPoint(x: 100, y: 100)); p.close()
    color.setFill(); p.fill()
}
hill(rgb(62, 45, 112), 330, NSPoint(x: 330, y: 520), NSPoint(x: 600, y: 180), 390)
hill(rgb(30, 27, 70), 240, NSPoint(x: 400, y: 150), NSPoint(x: 650, y: 420), 260)
rgb(255, 255, 255, 0.92).setFill()
NSBezierPath(ovalIn: NSRect(x: 357, y: 437, width: 310, height: 310)).fill()
let play = NSBezierPath()
play.move(to: NSPoint(x: 472, y: 510)); play.line(to: NSPoint(x: 472, y: 674)); play.line(to: NSPoint(x: 608, y: 592)); play.close()
rgb(62, 45, 112).setFill(); play.fill()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
