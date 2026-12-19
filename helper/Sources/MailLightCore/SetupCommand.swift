// What tb-unread-setup was asked to do. Kept separate from the command
// itself so it can be tested.
//
// Homebrew's wrapper always passes "--helper <path>", so "--uninstall" may
// arrive together with it; uninstalling then wins.

public enum SetupCommand: Equatable {
    case register(helperPath: String)
    case uninstall
    case usage(reason: String)

    public static let usageText = """
        usage: tb-unread-setup --helper /full/path/to/tb-unread
               tb-unread-setup --uninstall
        """

    public static func parse(_ arguments: [String]) -> SetupCommand {
        var helperPath: String?
        var uninstall = false
        var index = 0
        while index < arguments.count {
            switch arguments[index] {
            case "--uninstall":
                uninstall = true
            case "--helper":
                guard index + 1 < arguments.count else {
                    return .usage(reason: "--helper needs a path")
                }
                helperPath = arguments[index + 1]
                index += 1
            default:
                return .usage(reason: "unknown argument \(arguments[index])")
            }
            index += 1
        }

        if uninstall {
            return .uninstall
        }
        guard let helperPath else {
            return .usage(reason: "nothing to do")
        }
        guard helperPath.hasPrefix("/") else {
            return .usage(reason: "the helper path must be absolute, got \(helperPath)")
        }
        return .register(helperPath: helperPath)
    }
}
