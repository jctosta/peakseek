// Draws the PeakSeek app icon: a 24-hour UTC dial with the peak windows in
// orange and off-peak hours in blue, then packs it into an .icns file.
// Usage: swift scripts/make-icon.swift <output.icns>
import AppKit

let peakRanges: [(start: CGFloat, end: CGFloat)] = [(1, 4), (6, 10)]
let offPeakRanges: [(start: CGFloat, end: CGFloat)] = [(4, 6), (10, 25)]

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// macOS icon shape on a unit canvas: a superellipse on Apple's 824/1024 grid.
func squircle() -> NSBezierPath {
    let center: CGFloat = 0.5, radius: CGFloat = 412 / 1024, exponent: CGFloat = 5
    let path = NSBezierPath()
    for step in 0...360 {
        let t = CGFloat(step) * .pi / 180
        let x = center + radius * copysign(pow(abs(cos(t)), 2 / exponent), cos(t))
        let y = center + radius * copysign(pow(abs(sin(t)), 2 / exponent), sin(t))
        step == 0 ? path.move(to: NSPoint(x: x, y: y)) : path.line(to: NSPoint(x: x, y: y))
    }
    path.close()
    return path
}

/// Angle on a 24-hour dial: 00:00 at the top, running clockwise.
func angle(hour: CGFloat) -> CGFloat { 90 - hour * 15 }

func point(hour: CGFloat, radius: CGFloat) -> NSPoint {
    let radians = angle(hour: hour) * .pi / 180
    return NSPoint(x: 0.5 + radius * cos(radians), y: 0.5 + radius * sin(radians))
}

func drawIcon(pixels: Int) {
    let body = squircle()

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = .black.withAlphaComponent(0.3)
    shadow.shadowOffset = NSSize(width: 0, height: -0.01)
    shadow.shadowBlurRadius = 0.02
    shadow.set()
    color(0x0F172A).setFill()
    body.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(starting: color(0x0F172A), ending: color(0x2A3A57))!.draw(in: body, angle: 90)

    let gap: CGFloat = 0.12
    for (ranges, tint) in [(peakRanges, color(0xFB923C)), (offPeakRanges, color(0x38BDF8))] {
        for range in ranges {
            let arc = NSBezierPath()
            arc.appendArc(
                withCenter: NSPoint(x: 0.5, y: 0.5), radius: 0.29,
                startAngle: angle(hour: range.start + gap), endAngle: angle(hour: range.end - gap),
                clockwise: true
            )
            arc.lineWidth = 0.075
            tint.setStroke()
            arc.stroke()
        }
    }

    // Hour ticks only where they stay readable.
    if pixels >= 64 {
        for hour in 0..<24 {
            let major = hour % 6 == 0
            let tick = NSBezierPath()
            tick.move(to: point(hour: CGFloat(hour), radius: major ? 0.19 : 0.21))
            tick.line(to: point(hour: CGFloat(hour), radius: 0.235))
            tick.lineWidth = major ? 0.012 : 0.006
            tick.lineCapStyle = .round
            NSColor.white.withAlphaComponent(major ? 0.7 : 0.35).setStroke()
            tick.stroke()
        }
    }

    let hand = NSBezierPath()
    hand.move(to: NSPoint(x: 0.5, y: 0.5))
    hand.line(to: point(hour: 14, radius: 0.17))
    hand.lineWidth = 0.03
    hand.lineCapStyle = .round
    NSColor.white.setStroke()
    hand.stroke()
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: 0.468, y: 0.468, width: 0.064, height: 0.064)).fill()
}

func png(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(pixels), y: CGFloat(pixels))
    drawIcon(pixels: pixels)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift scripts/make-icon.swift <output.icns>\n".utf8))
    exit(64)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let iconset = FileManager.default.temporaryDirectory
    .appendingPathComponent(UUID().uuidString)
    .appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for points in [16, 32, 128, 256, 512] {
    try png(pixels: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try png(pixels: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    FileHandle.standardError.write(Data("iconutil failed with status \(iconutil.terminationStatus)\n".utf8))
    exit(1)
}
print("Wrote \(output.path)")
