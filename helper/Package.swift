// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "tb-unread",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "tb-unread", targets: ["tb-unread"]),
        .executable(name: "tb-unread-setup", targets: ["tb-unread-setup"]),
    ],
    targets: [
        // Everything testable: framing, validation, text cleaning, setup file.
        .target(name: "MailLightCore"),
        // The menu-bar helper Thunderbird starts.
        .executableTarget(name: "tb-unread", dependencies: ["MailLightCore"]),
        // Registers the helper with Thunderbird.
        .executableTarget(name: "tb-unread-setup", dependencies: ["MailLightCore"]),
        .testTarget(name: "MailLightCoreTests", dependencies: ["MailLightCore"]),
    ]
)
