// Registers (or unregisters) the menu-bar helper with Thunderbird.
//
//   tb-unread-setup --helper /full/path/to/tb-unread
//   tb-unread-setup --uninstall

import Foundation
import MailLightCore

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("tb-unread-setup: \(message)\n".utf8))
    exit(1)
}

let usage = """
    usage: tb-unread-setup --helper /full/path/to/tb-unread
           tb-unread-setup --uninstall
    """

let arguments = Array(CommandLine.arguments.dropFirst())
let manifestURL = Registration.manifestURL(home: FileManager.default.homeDirectoryForCurrentUser)

if arguments == ["--uninstall"] {
    do {
        try FileManager.default.removeItem(at: manifestURL)
        print("Removed \(manifestURL.path)")
    } catch CocoaError.fileNoSuchFile {
        print("Nothing to remove: \(manifestURL.path) does not exist.")
    } catch {
        fail("could not remove \(manifestURL.path): \(error.localizedDescription)")
    }
    exit(0)
}

guard arguments.count == 2, arguments[0] == "--helper" else {
    fail(usage)
}

let helperPath = arguments[1]
guard helperPath.hasPrefix("/") else {
    fail("the helper path must be absolute, got \(helperPath)")
}
guard FileManager.default.isExecutableFile(atPath: helperPath) else {
    fail("\(helperPath) is not an executable file")
}

do {
    try FileManager.default.createDirectory(
        at: manifestURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    let data = try Registration.manifestData(helperPath: helperPath)
    try data.write(to: manifestURL, options: .atomic)
} catch {
    fail("could not write \(manifestURL.path): \(error.localizedDescription)")
}

print(
    """
    Registered the helper with Thunderbird:
      \(manifestURL.path)

    Next:
      1. Install the "Unread Menu Bar" add-on in Thunderbird (or turn it off and on).
      2. Open System Settings > Menu Bar > Allow in the Menu Bar and switch
         on Thunderbird. Until you do, macOS hides the icon without telling you.
    """)
