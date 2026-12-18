import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
    NSRect(x: x, y: y, width: w, height: h)
}
func rounded(_ bounds: NSRect, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
}
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}
func gradient(_ path: NSBezierPath, _ start: NSColor, _ end: NSColor, angle: CGFloat = 90) {
    NSGradient(starting: start, ending: end)?.draw(in: path, angle: angle)
}
func fill(_ path: NSBezierPath, _ color: NSColor) { color.setFill(); path.fill() }
func stroke(_ path: NSBezierPath, _ width: CGFloat, _ color: NSColor) {
    path.lineWidth = width
    color.setStroke()
    path.stroke()
}

func mark(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor) {
    NSGraphicsContext.saveGraphicsState()
    let transform = AffineTransform(translationByX: x, byY: y)
    (transform as NSAffineTransform).concat()
    let path = NSBezierPath()
    let low = size * 0.29, high = size * 0.71
    path.appendRect(rect(low, low, high - low, high - low))
    for (a, b) in [(low, low), (high, low), (low, high), (high, high)] {
        let radius = size * 0.135
        let cx = a + (a == low ? -radius : radius)
        let cy = b + (b == low ? -radius : radius)
        path.appendOval(in: rect(cx - radius, cy - radius, radius * 2, radius * 2))
    }
    path.lineJoinStyle = .round
    stroke(path, size * 0.075, color)
    NSGraphicsContext.restoreGraphicsState()
}

func icon() {
    let shadow = NSShadow()
    shadow.shadowColor = rgb(0.03, 0.04, 0.15, 0.38)
    shadow.shadowBlurRadius = 31
    shadow.shadowOffset = NSSize(width: 0, height: -19)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    fill(rounded(rect(104, 105, 816, 816), 182), rgb(0.07, 0.11, 0.27))
    NSGraphicsContext.restoreGraphicsState()

    let tile = rounded(rect(104, 109, 816, 816), 182)
    gradient(tile, rgb(0.10, 0.15, 0.35), rgb(0.34, 0.33, 0.72), angle: 112)
    stroke(rounded(rect(108, 113, 808, 808), 179), 5, rgb(0.76, 0.84, 1, 0.38))

    let top = rounded(rect(246, 316, 532, 468), 111)
    fill(rounded(rect(242, 301, 540, 466), 114), rgb(0.03, 0.05, 0.18, 0.68))
    gradient(top, rgb(0.54, 0.61, 0.95), rgb(0.89, 0.93, 1), angle: 90)
    stroke(rounded(rect(251, 321, 522, 458), 107), 5, rgb(1, 1, 1, 0.57))
    gradient(rounded(rect(290, 367, 444, 371), 75), rgb(0.63, 0.69, 0.98), rgb(0.81, 0.88, 1))
    mark(393, 432, 238, rgb(0.16, 0.22, 0.49))

    for (index, x) in [292.0, 448.0, 604.0].enumerated() {
        let cap = rounded(rect(x, 216, 128, 55), 21)
        gradient(cap, rgb(0.39, 0.46, 0.83), index == 1 ? rgb(0.91, 0.91, 1) : rgb(0.63, 0.72, 1))
        stroke(cap, 3.5, rgb(0.87, 0.92, 1, 0.42))
    }
}

func bitmap(_ pixels: Int, draw: () -> Void) throws -> Data {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: bitmap) else { throw CocoaError(.fileWriteUnknown) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    let transform = AffineTransform(scale: CGFloat(pixels) / 1024)
    (transform as NSAffineTransform).concat()
    draw()
    NSGraphicsContext.restoreGraphicsState()
    guard let data = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
    return data
}

try bitmap(512, draw: icon).write(to: output.appendingPathComponent("Legend.png"))

try bitmap(40) {
    mark(249, 365, 526, .black)
    fill(rounded(rect(177, 141, 670, 105), 45), .black)
}.write(to: output.appendingPathComponent("LegendMenu.png"))
