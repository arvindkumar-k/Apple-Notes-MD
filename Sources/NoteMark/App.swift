import AppKit
import SwiftUI
import Carbon.HIToolbox

@main
enum NoteMarkMain {
    @MainActor static var delegate: AppDelegate?

    @MainActor static func main() {
        let app = NSApplication.shared
        let d = AppDelegate()
        delegate = d
        app.delegate = d
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private let settingsModel = SettingsModel()
    private var globalSearchKey: HotKey?
    private var trustTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        NotificationCenter.default.addObserver(forName: .healthChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateIcon() }
        }
        NotificationCenter.default.addObserver(forName: .prefsChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateIcon() }
        }

        globalSearchKey = HotKey(keyCode: kVK_ANSI_M, modifiers: cmdKey | optionKey) {
            guard Prefs.enabled else { return }
            SearchPanel.shared.showSearch()
        }

        Log.write("launch: trusted=\(Permissions.accessibility)")
        if Permissions.accessibility {
            let ok = MarkdownController.shared.start()
            Log.write("watching Notes: \(ok)")
        } else {
            AX.requestTrust()
            showSettings(tab: .permissions)
            waitForAccessibility()
        }
        HealthMonitor.shared.start()
        CheatSheetHUD.shared.start()
        NotesLibrary.shared.refreshTemplates()

        if !Prefs.didShowWelcome && Permissions.accessibility {
            Prefs.didShowWelcome = true
            showSettings(tab: .cheatSheet)
        }
        Updater.shared.askPermissionIfNeeded()
        Updater.shared.scheduleAutomaticChecks()
    }

    private func waitForAccessibility() {
        trustTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard Permissions.accessibility else { return }
                t.invalidate()
                MarkdownController.shared.start()
                HealthMonitor.shared.check()
                self?.settingsModel.refreshPermissions()
                if !Prefs.didShowWelcome {
                    Prefs.didShowWelcome = true
                    self?.showSettings(tab: .cheatSheet)
                }
            }
        }
    }

    // MARK: Status item

    private func updateIcon() {
        let name: String
        if !HealthMonitor.shared.isHealthy {
            name = "exclamationmark.triangle"
        } else if !Prefs.enabled {
            name = "pause.circle"
        } else {
            name = "number.square"
        }
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "NoteMark")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = HealthMonitor.shared.isHealthy ? "NoteMark" : "NoteMark needs attention"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        for problem in HealthMonitor.shared.problems {
            let item = NSMenuItem(title: "⚠︎ " + problem, action: #selector(openPermissions), keyEquivalent: "")
            item.target = self
            item.attributedTitle = wrapped("⚠︎ " + problem)
            menu.addItem(item)
        }
        if !HealthMonitor.shared.problems.isEmpty { menu.addItem(.separator()) }

        let enabled = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        enabled.target = self
        enabled.state = Prefs.enabled ? .on : .off
        menu.addItem(enabled)
        menu.addItem(.separator())

        let search = NSMenuItem(title: "Search Notes…", action: #selector(openSearch), keyEquivalent: "m")
        search.keyEquivalentModifierMask = [.command, .option]
        search.target = self
        menu.addItem(search)
        add(menu, "Markdown Cheat Sheet", #selector(openCheatSheet))
        add(menu, "Settings…", #selector(openGeneral), key: ",")
        add(menu, "Contact Developer…", #selector(contactDeveloper))
        menu.addItem(.separator())
        add(menu, "Save Diagnostics Report", #selector(saveDiagnostics))
        add(menu, "Check for Updates…", #selector(checkUpdates))
        add(menu, "About NoteMark", #selector(about))
        menu.addItem(.separator())
        add(menu, "Quit NoteMark", #selector(quit), key: "q")
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    private func wrapped(_ s: String) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.lineBreakMode = .byWordWrapping
        let width: CGFloat = 320
        let attr = NSMutableAttributedString(string: s, attributes: [
            .font: NSFont.menuFont(ofSize: 0),
            .foregroundColor: NSColor.systemOrange,
            .paragraphStyle: p,
        ])
        // Insert manual breaks so long messages don't make a very wide menu.
        var out = ""
        var line = ""
        for word in s.split(separator: " ") {
            let candidate = line.isEmpty ? String(word) : line + " " + word
            if (candidate as NSString).size(withAttributes: [.font: NSFont.menuFont(ofSize: 0)]).width > width {
                out += (out.isEmpty ? "" : "\n") + line
                line = String(word)
            } else {
                line = candidate
            }
        }
        out += (out.isEmpty ? "" : "\n") + line
        attr.mutableString.setString(out)
        return attr
    }

    @objc private func toggleEnabled() {
        Prefs.enabled.toggle()
        settingsModel.enabled = Prefs.enabled
        if !Prefs.enabled {
            SlashMenu.shared.hide()
            FormatBar.shared.hide()
        }
    }

    @objc private func openSearch() { SearchPanel.shared.showSearch() }
    @objc private func openCheatSheet() { showSettings(tab: .cheatSheet) }
    @objc private func openGeneral() { showSettings(tab: .general) }
    @objc private func openPermissions() { showSettings(tab: .permissions) }
    @objc private func checkUpdates() { Task { await Updater.shared.check(userInitiated: true) } }
    @objc private func saveDiagnostics() { Diagnostics.saveAndReveal() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func contactDeveloper() { Support.contact() }

    @objc private func about() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: Support.credits,
        ])
    }

    func openSettings(_ tab: SettingsTab) { showSettings(tab: tab) }

    private func showSettings(tab: SettingsTab) {
        settingsModel.refreshPermissions()
        settingsWindow?.close()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 560),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "NoteMark"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView(model: settingsModel, tab: tab))
        window.center()
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

/// How to reach the developer.
enum Support {
    static let email = "support@notemark.shop"
    static let website = URL(string: "https://notemark.shop")!

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// Opens a new email to support with the app and macOS version filled in.
    @MainActor static func contact() {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = email
        c.queryItems = [
            URLQueryItem(name: "subject", value: "NoteMark \(version)"),
            URLQueryItem(name: "body", value: "\n\n—\nNoteMark \(version), macOS \(os)"),
        ]
        if let url = c.url, NSWorkspace.shared.open(url) { return }
        // No mail app set up: copy the address instead.
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(email, forType: .string)
        let alert = NSAlert()
        alert.messageText = "Contact the developer"
        alert.informativeText = "Email \(email). The address is copied to your clipboard."
        alert.runModal()
    }

    static var credits: NSAttributedString {
        let s = NSMutableAttributedString(string: "Markdown for Apple Notes. Private, no account.\nQuestions or ideas: ")
        s.append(NSAttributedString(string: email, attributes: [.link: URL(string: "mailto:\(email)")!]))
        s.append(NSAttributedString(string: "\n"))
        s.append(NSAttributedString(string: "notemark.shop", attributes: [.link: website]))
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        s.addAttributes([.paragraphStyle: p, .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)],
                        range: NSRange(location: 0, length: s.length))
        return s
    }
}
