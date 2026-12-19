// Messages from the helper back to the add-on, sent on stdout with the same
// framing Thunderbird uses. There is only one:
//
//   {"line": 2, "type": "open"}   you clicked account line 2 in the menu
//
// The add-on checks the line number against the lines it last sent.

import Foundation

/// The framed "open" message for a click on account line `line` (from 0).
public func openRequest(line: Int) -> Data {
    // Built by hand: one whole number cannot need escaping, and the key
    // order stays fixed for the tests.
    let body = Data(#"{"line":\#(line),"type":"open"}"#.utf8)
    return encodeMessage(body)
}
