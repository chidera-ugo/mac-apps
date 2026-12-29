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
NSBezierPath(roundedRect: NSRect(x: 212, y: 262, width: 600, height: 500), xRadius: 80, yRadius: 80).fill()
let letters = NSAttributedString(string: "Aa", attributes: [
    .font: NSFont.systemFont(ofSize: 230, weight: .bold), .foregroundColor: rgb(62, 45, 112)])
letters.draw(at: NSPoint(x: 280, y: 440))
rgb(190, 82, 150, 0.6).setFill()
for (y, width) in [(400, 450), (330, 320)] {
    NSBezierPath(roundedRect: NSRect(x: 287, y: y, width: width, height: 34), xRadius: 17, yRadius: 17).fill()
}
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
