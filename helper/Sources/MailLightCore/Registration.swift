// The small JSON file that tells Thunderbird where the helper is and which
// add-on may talk to it.

import Foundation

public enum Registration {
    public static let hostName = "tb_unread_menubar"
    public static let extensionID = "tb-unread@drsjb80.github.io"

    /// The home folder: $HOME when it is set to an absolute path (as Unix
    /// tools expect, and as Homebrew's tests rely on), otherwise the
    /// account's home from the user database.
    public static func homeDirectory(
        environment: [String: String], fallback: URL
    ) -> URL {
        if let home = environment["HOME"], home.hasPrefix("/") {
            return URL(fileURLWithPath: home, isDirectory: true)
        }
        return fallback
    }

    /// Thunderbird reads this folder (Firefox uses one under
    /// "Application Support", which Thunderbird ignores).
    public static func manifestURL(home: URL) -> URL {
        return
            home
            .appendingPathComponent("Library/Mozilla/NativeMessagingHosts", isDirectory: true)
            .appendingPathComponent("\(hostName).json")
    }

    public static func manifestData(helperPath: String) throws -> Data {
        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Menu-bar mail light for Thunderbird",
            "path": helperPath,
            "type": "stdio",
            "allowed_extensions": [extensionID],
        ]
        return try JSONSerialization.data(
            withJSONObject: manifest,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
}
