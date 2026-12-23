import AppKit
import Testing

@testable import MailLightCore

private let scale = 4

/// Draws the icon on a background of its own color, the hardest case to see.
private func render(_ display: Display) throws -> NSBitmapImageRep {
    let icon = try #require(envelopeIcon(for: display))
    let bitmap = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(icon.size.width.rounded(.up)) * scale,
            pixelsHigh: Int(icon.size.height.rounded(.up)) * scale,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    bitmap.size = NSSize(width: bitmap.pixelsWide / scale, height: bitmap.pixelsHigh / scale)
    let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap))
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    NSColor(deviceRed: display.red, green: display.green, blue: display.blue, alpha: 1).setFill()
    NSRect(origin: .zero, size: bitmap.size).fill()
    icon.draw(in: NSRect(origin: .zero, size: icon.size))
    return bitmap
}

private func isWhite(_ color: NSColor?) -> Bool {
    guard let color else { return false }
    return min(color.redComponent, color.greenComponent, color.blueComponent) > 0.95
}

@Test(arguments: [
    Display(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255, count: nil, lines: []),
    Display(red: 0, green: 0x7A / 255, blue: 1, count: nil, lines: []),
])
func outlineSurroundsEnvelope(display: Display) throws {
    let bitmap = try render(display)
    let middleRow = bitmap.pixelsHigh / 2
    let whiteColumns = (0..<bitmap.pixelsWide).filter { column in
        isWhite(bitmap.colorAt(x: column, y: middleRow))
    }
    let first = try #require(whiteColumns.first)
    let last = try #require(whiteColumns.last)
    #expect(first < bitmap.pixelsWide / 4)
    #expect(last > bitmap.pixelsWide * 3 / 4)
    // The envelope itself keeps its color.
    #expect(whiteColumns.count < bitmap.pixelsWide / 2)
}

@Test func iconKeepsItsOwnColorsAndDescription() throws {
    let icon = try #require(envelopeIcon(for: .waiting))
    #expect(!icon.isTemplate)
    #expect("Thunderbird mail" == icon.accessibilityDescription)
}
