// The loop the helper's background thread runs: read messages until the
// stream closes, hand each valid display on, skip invalid ones.

import Foundation

public func runReader(
    source: ByteSource,
    onDisplay: (Display) -> Void,
    log: (String) -> Void
) {
    while true {
        let body: Data?
        do {
            body = try readMessage(from: source)
        } catch {
            log("stopping, the connection is broken: \(error)")
            return
        }
        guard let body else {
            return  // Thunderbird closed the connection
        }
        do {
            onDisplay(try parseDisplay(body))
        } catch {
            log("ignored a bad message: \(error)")
        }
    }
}
