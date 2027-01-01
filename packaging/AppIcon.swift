import AppKit

// Fixed pixel canvas: builds must not depend on the attached display's scale.
let args = CommandLine.arguments
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSGraphicsContext.current!.imageInterpolation = .high
NSRect(x: 0, y: 0, width: 1024, height: 1024).fill(using: .clear)
let bounds = NSRect(x: 100, y: 100, width: 824, height: 824)
// Flatten the curves gradually where the glass meets each straight edge.
let tile = NSBezierPath()
tile.move(to: NSPoint(x: 512, y: 924))
for quarter in 0..<4 {
    func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
        var dx = x - 512, dy = y - 512
        for _ in 0..<quarter { (dx, dy) = (dy, -dx) }
        return NSPoint(x: 512 + dx, y: 512 + dy)
    }
    tile.line(to: point(630, 924))
    tile.curve(to: point(869, 869), controlPoint1: point(760, 924), controlPoint2: point(820, 918))
    tile.curve(to: point(924, 630), controlPoint1: point(918, 820), controlPoint2: point(924, 760))
    tile.line(to: point(924, 512))
}
tile.close()
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSColor.white.setFill()
tile.fill()
NSGraphicsContext.restoreGraphicsState()
tile.addClip()
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
}
NSGradient(colors: [rgb(255, 92, 94), rgb(255, 48, 61), rgb(224, 6, 39)])!
    .draw(in: bounds, angle: -90)

// Negative space keeps all three lenses legible at Dock size.
let signal = NSBezierPath(roundedRect: NSRect(x: 388, y: 234, width: 248, height: 556),
                          xRadius: 72, yRadius: 72)
signal.windingRule = .evenOdd
for y: CGFloat in [350, 512, 674] {
    signal.appendOval(in: NSRect(x: 448, y: y - 64, width: 128, height: 128))
    for side: CGFloat in [-1, 1] {
        func p(_ x: CGFloat, _ dy: CGFloat) -> NSPoint { NSPoint(x: 512 + side * x, y: y + dy) }
        signal.move(to: p(153, 51))
        signal.line(to: p(240, 51))
        signal.curve(to: p(257, 26), controlPoint1: p(255, 51), controlPoint2: p(262, 40))
        signal.curve(to: p(153, -65), controlPoint1: p(241, -19), controlPoint2: p(203, -52))
        signal.close()
    }
}
NSGraphicsContext.saveGraphicsState()
shadow.shadowColor = rgb(127, 0, 16).withAlphaComponent(0.36)
shadow.shadowBlurRadius = 17
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
NSColor.white.setFill()
signal.fill()
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
signal.addClip()
NSGradient(colors: [.white, rgb(255, 248, 248), rgb(255, 214, 216)])!
    .draw(in: signal.bounds, angle: -90)
NSColor.white.withAlphaComponent(0.88).setStroke()
signal.lineWidth = 8
signal.stroke()
NSGraphicsContext.restoreGraphicsState()
// Directional reflections on the lip, fading into the sides.
let context = NSGraphicsContext.current!.cgContext
context.addPath(tile.cgPath)
context.setLineWidth(15)
context.replacePathWithStrokedPath()
context.clip()
let highlights: [CGFloat] = [0.86, 0.16, 0.05, 0.52]
NSGradient(colors: highlights.map { NSColor.white.withAlphaComponent($0) })!
    .draw(in: bounds, angle: -62)
NSGraphicsContext.current = nil
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[1]))
