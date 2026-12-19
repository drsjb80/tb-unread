// The "display" message: the add-on decides everything and tells the
// helper exactly what to draw.
//
//   {"type": "display", "color": "#34C759", "count": null,
//    "lines": ["Work: 0 new", "Home: 0 new"]}
//
// Every field is checked here before anything reaches the screen.

import Foundation

/// A message arrived intact but its contents are not what we expect.
public enum InvalidMessage: Error, Equatable {
    case notJSON
    case wrongType
    case badColor
    case badFields
    case badCount
    case tooManyLines
}

/// Everything the menu bar shows. Colour channels run from 0.0 to 1.0.
public struct Display: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let count: Int?  // nil means "show the icon only"
    public let lines: [String]

    public init(red: Double, green: Double, blue: Double, count: Int?, lines: [String]) {
        self.red = red
        self.green = green
        self.blue = blue
        self.count = count
        self.lines = lines
    }

    /// Shown until the add-on's first message arrives.
    public static let waiting = Display(
        red: 0.6, green: 0.6, blue: 0.6, count: nil, lines: ["Waiting for Thunderbird\u{2026}"])
}

// The JSON as sent. Decodable rejects wrong types for us: a string, a
// fraction or true/false where a whole number belongs all fail to decode.
private struct MessageType: Decodable {
    let type: String
}

private struct RawDisplay: Decodable {
    let color: String
    let count: Int?
    let lines: [String]
}

private let hexDigits = Set("0123456789abcdefABCDEF")

/// Turn "#RRGGBB" into three channels between 0.0 and 1.0.
public func parseColor(_ text: String) throws -> (Double, Double, Double) {
    let characters = Array(text)
    guard characters.count == 7, characters[0] == "#",
        characters.dropFirst().allSatisfy({ hexDigits.contains($0) })
    else {
        throw InvalidMessage.badColor
    }
    func channel(_ start: Int) -> Double {
        let pair = String(characters[start...start + 1])
        return Double(UInt8(pair, radix: 16)!) / 255  // safe: checked above
    }
    return (channel(1), channel(3), channel(5))
}

public func parseDisplay(_ body: Data) throws -> Display {
    let decoder = JSONDecoder()
    guard let kind = try? decoder.decode(MessageType.self, from: body) else {
        throw InvalidMessage.notJSON
    }
    guard kind.type == "display" else {
        throw InvalidMessage.wrongType
    }
    guard let raw = try? decoder.decode(RawDisplay.self, from: body) else {
        throw InvalidMessage.badFields  // a field is missing or has the wrong type
    }

    let (red, green, blue) = try parseColor(raw.color)

    if let count = raw.count, count < 0 || count > Limits.maxCount {
        throw InvalidMessage.badCount
    }
    if raw.lines.count > Limits.maxLines {
        throw InvalidMessage.tooManyLines
    }
    let lines = makeUnique(raw.lines.map(cleanText))

    return Display(red: red, green: green, blue: blue, count: raw.count, lines: lines)
}
