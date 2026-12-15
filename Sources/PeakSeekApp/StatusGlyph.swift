import AppKit

/// Menu bar template glyphs: a solid disc with a cut-out exclamation mark for
/// peak hours, and a ring with a thumbs-up for off-peak hours.
@MainActor
enum StatusGlyph {
    static let peak = make(peak: true)
    static let offPeak = make(peak: false)

    private static func make(peak: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let face = NSBezierPath(ovalIn: rect.insetBy(dx: 1.25, dy: 1.25))
            let symbol = NSImage(
                systemSymbolName: peak ? "exclamationmark" : "hand.thumbsup.fill",
                accessibilityDescription: nil
            )?.withSymbolConfiguration(
                NSImage.SymbolConfiguration(pointSize: peak ? 10 : 8, weight: peak ? .black : .semibold)
            )
            NSColor.black.set()
            if peak {
                face.fill()
            } else {
                face.lineWidth = 1.5
                face.stroke()
            }
            if let symbol {
                let size = symbol.size
                let symbolRect = NSRect(
                    x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                    width: size.width, height: size.height
                )
                symbol.draw(in: symbolRect, from: .zero, operation: peak ? .destinationOut : .sourceOver, fraction: 1)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
