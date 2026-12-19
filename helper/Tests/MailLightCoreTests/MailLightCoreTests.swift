import Foundation
import Testing

@testable import MailLightCore

// MARK: - helpers

func json(_ object: Any) -> Data {
    return try! JSONSerialization.data(withJSONObject: object)
}

func displayMessage(_ changes: [String: Any] = [:]) -> Data {
    var message: [String: Any] = [
        "type": "display", "color": "#34C759", "count": NSNull(), "lines": ["Work: 0 new"],
    ]
    for (key, value) in changes {
        message[key] = value
    }
    return json(message)
}

// MARK: - framing

@Test func readsOneMessage() throws {
    let source = DataByteSource(encodeMessage(json(["type": "display"])))
    let body = try readMessage(from: source)
    #expect(body == json(["type": "display"]))
}

@Test func readsMessagesInOrderThenNilAtEnd() throws {
    let source = DataByteSource(encodeMessage(Data("1".utf8)) + encodeMessage(Data("2".utf8)))
    #expect(try readMessage(from: source) == Data("1".utf8))
    #expect(try readMessage(from: source) == Data("2".utf8))
    #expect(try readMessage(from: source) == nil)
}

@Test func emptyStreamMeansClosed() throws {
    #expect(try readMessage(from: DataByteSource(Data())) == nil)
}

@Test func partialHeaderIsProtocolError() {
    #expect(throws: ProtocolError.truncatedHeader) {
        try readMessage(from: DataByteSource(Data([5, 0])))
    }
}

@Test func truncatedBodyIsProtocolError() {
    let framed = encodeMessage(Data("{\"a\":1}".utf8))
    #expect(throws: ProtocolError.truncatedBody) {
        try readMessage(from: DataByteSource(framed.dropLast(2)))
    }
}

@Test func oversizedLengthIsRejectedBeforeReadingBody() {
    var length = UInt32(Limits.maxMessageBytes + 1)
    let header = Data(bytes: &length, count: 4)
    #expect(throws: ProtocolError.tooLarge(Limits.maxMessageBytes + 1)) {
        try readMessage(from: DataByteSource(header))
    }
}

/// A source that hands out one byte at a time, like a slow pipe.
final class TrickleSource: ByteSource {
    private let inner: DataByteSource
    init(_ data: Data) { inner = DataByteSource(data) }
    func read(upTo count: Int) -> Data { inner.read(upTo: min(count, 1)) }
}

@Test func reassemblesMessagesSplitAcrossReads() throws {
    let source = TrickleSource(encodeMessage(json(["type": "display"])))
    #expect(try readMessage(from: source) == json(["type": "display"]))
}

// MARK: - display messages

@Test func parsesIconOnlyDisplay() throws {
    let display = try parseDisplay(displayMessage())
    #expect(
        display
            == Display(
                red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255, count: nil,
                lines: ["Work: 0 new"]))
}

@Test func parsesDisplayWithCount() throws {
    #expect(try parseDisplay(displayMessage(["count": 3])).count == 3)
}

@Test func missingCountMeansIconOnly() throws {
    let message = json(["type": "display", "color": "#000000", "lines": []])
    #expect(try parseDisplay(message).count == nil)
}

@Test(arguments: [
    (Data("not json".utf8), InvalidMessage.notJSON),
    (json([1, 2]), InvalidMessage.notJSON),
    (json(["type": "counts", "accounts": []]), InvalidMessage.wrongType),
    (displayMessage(["type": "other"]), InvalidMessage.wrongType),
    (displayMessage(["color": NSNull()]), InvalidMessage.badFields),
    (displayMessage(["color": "green"]), InvalidMessage.badColor),
    (displayMessage(["color": "#12345"]), InvalidMessage.badColor),
    (displayMessage(["color": "#1234567"]), InvalidMessage.badColor),
    (displayMessage(["color": "#GG0000"]), InvalidMessage.badColor),
    (displayMessage(["color": "#+f+f+f"]), InvalidMessage.badColor),
    (
        displayMessage(["color": "#\u{FF11}\u{FF12}\u{FF13}\u{FF14}\u{FF15}\u{FF16}"]),
        InvalidMessage.badColor
    ),
    (displayMessage(["count": -1]), InvalidMessage.badCount),
    (displayMessage(["count": 1_000_000_000_000]), InvalidMessage.badCount),
    (displayMessage(["count": 1.5]), InvalidMessage.badFields),
    (displayMessage(["count": "3"]), InvalidMessage.badFields),
    (displayMessage(["count": true]), InvalidMessage.badFields),
    (displayMessage(["lines": "Work"]), InvalidMessage.badFields),
    (displayMessage(["lines": [5]]), InvalidMessage.badFields),
    (displayMessage(["lines": NSNull()]), InvalidMessage.badFields),
])
func rejectsMalformedMessages(message: Data, expected: InvalidMessage) {
    #expect(throws: expected) {
        try parseDisplay(message)
    }
}

@Test func rejectsTooManyLines() {
    let lines = Array(repeating: "x", count: Limits.maxLines + 1)
    #expect(throws: InvalidMessage.tooManyLines) {
        try parseDisplay(displayMessage(["lines": lines]))
    }
}

@Test func parseColorHandlesBothCases() throws {
    let lower = try parseColor("#ff0000")
    let upper = try parseColor("#00FF00")
    #expect(lower == (1.0, 0.0, 0.0))
    #expect(upper == (0.0, 1.0, 0.0))
}

@Test func linesAreCleanedAndMadeUnique() throws {
    let display = try parseDisplay(displayMessage(["lines": ["Gmail: 1 new", "Gm\nail: 1 new"]]))
    #expect(display.lines == ["Gmail: 1 new", "Gmail: 1 new (2)"])
}

// MARK: - text

@Test func cleanTextRemovesControlAndBidiCharacters() {
    #expect(cleanText("Wo\nrk\u{202E}\u{0}") == "Work")
}

@Test func cleanTextCollapsesWhitespace() {
    #expect(cleanText("  My \t  Mail  ") == "My Mail")
}

@Test func cleanTextTruncatesLongText() {
    let cleaned = cleanText(String(repeating: "x", count: 500))
    #expect(cleaned.count == Limits.maxLineLength)
    #expect(cleaned.hasSuffix("\u{2026}"))
}

@Test func cleanTextNeverReturnsEmpty() {
    #expect(cleanText("\n\t") == "(blank)")
}

@Test func makeUniqueNumbersRepeats() {
    #expect(makeUnique(["a", "a", "b", "a"]) == ["a", "a (2)", "b", "a (3)"])
}

// MARK: - reader loop

func runCollecting(_ data: Data) -> (displays: [Display], logs: [String]) {
    var displays: [Display] = []
    var logs: [String] = []
    runReader(
        source: DataByteSource(data), onDisplay: { displays.append($0) }, log: { logs.append($0) })
    return (displays, logs)
}

@Test func readerDeliversValidDisplays() {
    let result = runCollecting(encodeMessage(displayMessage(["count": 4])))
    #expect(result.displays.map(\.count) == [4])
    #expect(result.logs.isEmpty)
}

@Test func readerSkipsBadMessageButKeepsReading() {
    let data = encodeMessage(json(["type": "bogus"])) + encodeMessage(displayMessage())
    let result = runCollecting(data)
    #expect(result.displays.count == 1)
    #expect(result.logs.count == 1)
}

@Test func readerStopsOnBrokenStream() {
    let data = encodeMessage(displayMessage()) + Data([1, 2])
    let result = runCollecting(data)
    #expect(result.displays.count == 1)
    #expect(result.logs.first?.contains("broken") == true)
}

// MARK: - registration file

@Test func manifestPointsAtHelperAndAllowsOnlyOurAddOn() throws {
    let data = try Registration.manifestData(
        helperPath: "/opt/homebrew/opt/tb-unread/bin/tb-unread")
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["name"] as? String == "tb_unread_menubar")
    #expect(object["path"] as? String == "/opt/homebrew/opt/tb-unread/bin/tb-unread")
    #expect(object["type"] as? String == "stdio")
    #expect(object["allowed_extensions"] as? [String] == ["tb-unread@drsjb80.github.io"])
}

@Test func manifestEscapesAwkwardPaths() throws {
    let path = "/Users/a \"quoted\" name/tb-unread"
    let data = try Registration.manifestData(helperPath: path)
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["path"] as? String == path)
}

@Test func manifestLivesWhereThunderbirdLooks() {
    let url = Registration.manifestURL(home: URL(fileURLWithPath: "/Users/someone"))
    #expect(
        url.path == "/Users/someone/Library/Mozilla/NativeMessagingHosts/tb_unread_menubar.json")
}

// MARK: - setup command

@Test func setupRegistersAnAbsoluteHelperPath() {
    #expect(
        SetupCommand.parse(["--helper", "/x/tb-unread"]) == .register(helperPath: "/x/tb-unread"))
}

@Test func setupUninstallsAloneOrAlongsideHelper() {
    #expect(SetupCommand.parse(["--uninstall"]) == .uninstall)
    #expect(SetupCommand.parse(["--helper", "/x/tb-unread", "--uninstall"]) == .uninstall)
    #expect(SetupCommand.parse(["--uninstall", "--helper", "/x/tb-unread"]) == .uninstall)
}

@Test(arguments: [
    [String](),
    ["--helper"],
    ["--helper", "relative/tb-unread"],
    ["--bogus"],
    ["--helper", "/x/tb-unread", "extra"],
])
func setupRejectsBadArguments(arguments: [String]) {
    guard case .usage = SetupCommand.parse(arguments) else {
        Issue.record("expected usage for \(arguments)")
        return
    }
}

// MARK: - home folder

@Test func homeComesFromEnvironmentWhenSet() {
    let fallback = URL(fileURLWithPath: "/Users/real")
    let home = Registration.homeDirectory(environment: ["HOME": "/tmp/test"], fallback: fallback)
    #expect(home.path == "/tmp/test")
}

@Test(arguments: [[String: String](), ["HOME": ""], ["HOME": "relative/home"]])
func homeFallsBackWhenUnsetOrNotAbsolute(environment: [String: String]) {
    let fallback = URL(fileURLWithPath: "/Users/real")
    #expect(Registration.homeDirectory(environment: environment, fallback: fallback) == fallback)
}

// MARK: - open requests (helper to add-on)

@Test func openRequestIsAFramedOpenMessage() throws {
    let framed = openRequest(line: 2)
    let body = try #require(try readMessage(from: DataByteSource(framed)))
    let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    #expect(object["type"] as? String == "open")
    #expect(object["line"] as? Int == 2)
    #expect(object.count == 2)
}

@Test func openRequestForTheFirstLine() throws {
    let body = try #require(try readMessage(from: DataByteSource(openRequest(line: 0))))
    #expect(String(decoding: body, as: UTF8.self) == #"{"line":0,"type":"open"}"#)
}
