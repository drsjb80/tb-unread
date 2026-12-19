// Thunderbird's native-messaging framing: each message is a 4-byte length
// in native byte order, followed by that many bytes of UTF-8 JSON.

import Foundation

public enum Limits {
    // Our messages are tiny. Refusing anything large protects the helper
    // from a runaway or malformed sender making it allocate lots of memory.
    public static let maxMessageBytes = 64 * 1024
    public static let maxLines = 100
    public static let maxLineLength = 80
    public static let maxCount = 10_000_000
}

/// The byte stream is broken; message boundaries can no longer be trusted.
public enum ProtocolError: Error, Equatable {
    case truncatedHeader
    case truncatedBody
    case tooLarge(Int)
}

/// Somewhere to read bytes from. Returns empty data at end of stream.
public protocol ByteSource {
    func read(upTo count: Int) -> Data
}

/// Reads standard input (or any file handle).
public final class FileHandleByteSource: ByteSource {
    private let handle: FileHandle

    public init(_ handle: FileHandle) {
        self.handle = handle
    }

    public func read(upTo count: Int) -> Data {
        // read(upToCount:) returns nil or empty data at end of stream.
        return (try? handle.read(upToCount: count)) ?? Data()
    }
}

/// Reads from bytes held in memory; used by the tests.
public final class DataByteSource: ByteSource {
    private var remaining: Data

    public init(_ data: Data) {
        remaining = data
    }

    public func read(upTo count: Int) -> Data {
        let chunk = remaining.prefix(count)
        remaining = remaining.dropFirst(chunk.count)
        return Data(chunk)
    }
}

/// Keep reading until we have `count` bytes or the stream ends.
func readExactly(_ count: Int, from source: ByteSource) -> Data {
    var collected = Data()
    while collected.count < count {
        let chunk = source.read(upTo: count - collected.count)
        if chunk.isEmpty {
            break
        }
        collected.append(chunk)
    }
    return collected
}

/// Read one message body. Returns nil when Thunderbird closes the stream.
public func readMessage(from source: ByteSource) throws -> Data? {
    let header = readExactly(4, from: source)
    if header.isEmpty {
        return nil
    }
    if header.count != 4 {
        throw ProtocolError.truncatedHeader
    }

    let length = Int(header.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
    if length > Limits.maxMessageBytes {
        throw ProtocolError.tooLarge(length)
    }

    let body = readExactly(length, from: source)
    if body.count != length {
        throw ProtocolError.truncatedBody
    }
    return body
}

/// Frame a message the way Thunderbird does (used by the tests).
public func encodeMessage(_ body: Data) -> Data {
    var length = UInt32(body.count)
    var framed = Data(bytes: &length, count: 4)
    framed.append(body)
    return framed
}
