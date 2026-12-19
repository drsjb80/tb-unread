// Menu-bar helper that shows Thunderbird's mail status.
//
// Thunderbird starts this program itself (native messaging) and tells it
// on stdin exactly what to show. It lives exactly as long as Thunderbird
// keeps the connection open.
//
// Clicking an account line also tells the add-on, on stdout, which line
// it was, so the add-on can open that account's inbox.
//
// Threading: AppKit may only be used from the main thread. A background
// thread reads stdin; each validated Display (an immutable, Sendable
// value) is handed to the main queue, which updates the menu bar. Only the
// main thread writes to stdout, so writes never interleave.

import AppKit
import MailLightCore

let iconPointSize: CGFloat = 18  // menu-bar symbols are usually about 13-15 points
let thunderbirdBundleID = "org.mozilla.thunderbird"

func log(_ text: String) {
    // stdout is the message channel back to Thunderbird: logs go to stderr.
    FileHandle.standardError.write(Data("tb-unread: \(text)\n".utf8))
}

func envelopeIcon(for display: Display) -> NSImage? {
    let color = NSColor(srgbRed: display.red, green: display.green, blue: display.blue, alpha: 1)
    let size = NSImage.SymbolConfiguration(pointSize: iconPointSize, weight: .regular)
    let colors = NSImage.SymbolConfiguration(paletteColors: [color])
    let symbol = NSImage(
        systemSymbolName: "envelope.fill", accessibilityDescription: "Thunderbird mail")
    let image = symbol?.withSymbolConfiguration(size.applying(colors))
    // Template images are drawn in the menu bar's own black/white color;
    // turning that off keeps the chosen color.
    image?.isTemplate = false
    return image
}

@MainActor
final class StatusController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    func show(_ display: Display) {
        if let button = statusItem.button {
            button.image = envelopeIcon(for: display)
            button.imagePosition = .imageLeading
            button.title = display.count.map { " \($0)" } ?? ""
        }
        statusItem.menu = makeMenu(lines: display.lines)
    }

    private func makeMenu(lines: [String]) -> NSMenu {
        let menu = NSMenu()
        if lines.isEmpty {
            menu.addItem(item("No inboxes found", action: #selector(openThunderbird)))
        }
        for (index, line) in lines.enumerated() {
            let accountItem = item(line, action: #selector(openAccount(_:)))
            accountItem.tag = index  // which line, for the add-on
            menu.addItem(accountItem)
        }
        menu.addItem(.separator())
        menu.addItem(item("Open Thunderbird", action: #selector(openThunderbird)))
        menu.addItem(item("Quit", action: #selector(quit)))
        return menu
    }

    private func item(_ title: String, action: Selector) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: "")
        menuItem.target = self
        return menuItem
    }

    @objc private func openAccount(_ sender: NSMenuItem) {
        do {
            try FileHandle.standardOutput.write(contentsOf: openRequest(line: sender.tag))
        } catch {
            // Thunderbird has gone; bringing it forward below still helps.
            log("could not tell Thunderbird which account: \(error)")
        }
        openThunderbird()
    }

    @objc private func openThunderbird() {
        // Launch by bundle identifier: no shell and nothing from a message.
        guard
            let url = NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: thunderbirdBundleID)
        else {
            log("could not find Thunderbird")
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}

// If Thunderbird closes the pipe, a write would otherwise kill the helper
// with SIGPIPE; ignoring it turns that into an error we can log.
signal(SIGPIPE, SIG_IGN)

let application = NSApplication.shared
application.setActivationPolicy(.accessory)  // menu bar only, no Dock icon

let controller = StatusController()
controller.show(.waiting)

let reader = Thread {
    runReader(
        source: FileHandleByteSource(.standardInput),
        onDisplay: { display in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { controller.show(display) }
            }
        },
        log: log)
    // Thunderbird closed the connection (or it broke): time to go.
    DispatchQueue.main.async {
        MainActor.assumeIsolated { NSApplication.shared.terminate(nil) }
    }
}
reader.start()
application.run()
