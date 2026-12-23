// Draws the menu-bar envelope: the chosen color with a white outline, so it
// stays visible when the menu bar behind it is a similar color.

import AppKit

let iconPointSize: CGFloat = 18  // menu-bar symbols are usually about 13-15 points
let outlineWidth: CGFloat = 1.25
let outlineSteps = 16  // enough copies around the circle to look smooth

public func envelopeIcon(for display: Display) -> NSImage? {
    let color = NSColor(srgbRed: display.red, green: display.green, blue: display.blue, alpha: 1)
    guard let envelope = envelopeSymbol(color: color),
        let silhouette = envelopeSymbol(color: .white)
    else {
        return nil
    }
    let size = NSSize(
        width: envelope.size.width + 2 * outlineWidth,
        height: envelope.size.height + 2 * outlineWidth)
    // A drawing handler, unlike a fixed bitmap, stays sharp on every display.
    let icon = NSImage(size: size, flipped: false) { _ in
        // Symbols have no outline setting, so white copies shifted in every
        // direction stick out around the edge of the colored one.
        for offset in outlineOffsets() {
            draw(silhouette, at: offset)
        }
        draw(envelope, at: NSPoint(x: outlineWidth, y: outlineWidth))
        return true
    }
    // Template images are drawn in the menu bar's own black/white color;
    // turning that off keeps the chosen color.
    icon.isTemplate = false
    icon.accessibilityDescription = "Thunderbird mail"
    return icon
}

func envelopeSymbol(color: NSColor) -> NSImage? {
    let size = NSImage.SymbolConfiguration(pointSize: iconPointSize, weight: .regular)
    let colors = NSImage.SymbolConfiguration(paletteColors: [color])
    let symbol = NSImage(systemSymbolName: "envelope.fill", accessibilityDescription: nil)
    return symbol?.withSymbolConfiguration(size.applying(colors))
}

func outlineOffsets() -> [NSPoint] {
    return (0..<outlineSteps).map { step in
        let angle = 2 * CGFloat.pi * CGFloat(step) / CGFloat(outlineSteps)
        return NSPoint(
            x: outlineWidth + outlineWidth * cos(angle),
            y: outlineWidth + outlineWidth * sin(angle))
    }
}

func draw(_ image: NSImage, at origin: NSPoint) {
    image.draw(in: NSRect(origin: origin, size: image.size))
}
