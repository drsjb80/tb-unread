// Making text from a message safe to show in a menu.

import Foundation

// Control, formatting (including bidirectional overrides), surrogate,
// private-use and unassigned characters are never shown.
private let hiddenCategories: Set<Unicode.GeneralCategory> = [
    .control, .format, .surrogate, .privateUse, .unassigned,
]

/// Remove invisible and control characters, collapse whitespace, and cut
/// long text short, so a strange account name cannot disguise itself or
/// break the menu layout.
public func cleanText(_ raw: String) -> String {
    var visible = String.UnicodeScalarView()
    for scalar in raw.unicodeScalars
    where !hiddenCategories.contains(scalar.properties.generalCategory) {
        visible.append(scalar)
    }
    let words = String(visible).split(whereSeparator: { $0.isWhitespace })
    var text = words.joined(separator: " ")
    if text.count > Limits.maxLineLength {
        text = String(text.prefix(Limits.maxLineLength - 1)) + "\u{2026}"
    }
    return text.isEmpty ? "(blank)" : text
}

/// Menu items with identical text are confusing; number the repeats.
public func makeUnique(_ lines: [String]) -> [String] {
    var unique: [String] = []
    for line in lines {
        var candidate = line
        var copyNumber = 2
        while unique.contains(candidate) {
            candidate = "\(line) (\(copyNumber))"
            copyNumber += 1
        }
        unique.append(candidate)
    }
    return unique
}
