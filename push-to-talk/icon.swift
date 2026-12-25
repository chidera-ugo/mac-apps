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
NSGradient(colors: [rgb(30, 27, 70), rgb(62, 45, 112), rgb(190, 82, 150)])!.draw(in: tile.bounds, angle: 90)
rgb(255, 255, 255, 0.95).setFill()
NSBezierPath(roundedRect: NSRect(x: 412, y: 430, width: 200, height: 370), xRadius: 100, yRadius: 100).fill()
rgb(255, 255, 255, 0.95).setStroke()
let stand = NSBezierPath()
stand.lineWidth = 46
stand.lineCapStyle = .round
stand.appendArc(withCenter: NSPoint(x: 512, y: 530), radius: 180, startAngle: 180, endAngle: 360)
stand.move(to: NSPoint(x: 512, y: 350)); stand.line(to: NSPoint(x: 512, y: 248))
stand.move(to: NSPoint(x: 410, y: 248)); stand.line(to: NSPoint(x: 614, y: 248))
stand.stroke()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
