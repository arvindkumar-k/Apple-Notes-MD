import AppKit

/// Checks a GitHub "latest release" feed and installs a newer DMG in one click.
@MainActor
final class Updater {
    static let shared = Updater()

    struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        let tag_name: String
        let html_url: URL?
        let body: String?
        let assets: [Asset]
    }

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    private var feedURL: URL? {
        (Bundle.main.object(forInfoDictionaryKey: "NMUpdateFeedURL") as? String).flatMap(URL.init(string:))
    }

    /// Asks once whether update checks are allowed.
    func askPermissionIfNeeded() {
        guard Prefs.updateChecksAllowed == nil else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Check for NoteMark updates automatically?"
        alert.informativeText = "NoteMark can look for a newer version once a day. Only the version number is fetched; nothing about you or your notes is sent."
        alert.addButton(withTitle: "Check Automatically")
        alert.addButton(withTitle: "Don't Check")
        Prefs.updateChecksAllowed = alert.runModal() == .alertFirstButtonReturn
    }

    func scheduleAutomaticChecks() {
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            MainActor.assumeIsolated { Updater.shared.checkIfDue() }
        }
        checkIfDue()
    }

    private func checkIfDue() {
        guard Prefs.updateChecksAllowed == true else { return }
        if let last = Prefs.lastUpdateCheck, Date().timeIntervalSince(last) < 86_400 { return }
        Task { await check(userInitiated: false) }
    }

    func check(userInitiated: Bool) async {
        guard let feedURL else { return }
        Prefs.lastUpdateCheck = Date()
        do {
            var req = URLRequest(url: feedURL)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let release = try JSONDecoder().decode(Release.self, from: data)
            let latest = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            guard Self.isVersion(latest, newerThan: currentVersion) else {
                if userInitiated { info("You're up to date", "NoteMark \(currentVersion) is the latest version.") }
                return
            }
            offer(release, version: latest)
        } catch {
            if userInitiated { info("Couldn't check for updates", "The update server didn't answer. Try again later.") }
        }
    }

    static func isVersion(_ a: String, newerThan b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private func info(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    private func offer(_ release: Release, version: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "NoteMark \(version) is available"
        a.informativeText = "You have \(currentVersion). " + (release.body.map { String($0.prefix(600)) } ?? "")
        a.addButton(withTitle: "Install and Relaunch")
        a.addButton(withTitle: "Later")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        guard let dmg = release.assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") }) else {
            if let page = release.html_url { NSWorkspace.shared.open(page) }
            return
        }
        Task { await install(from: dmg.browser_download_url) }
    }

    private func install(from url: URL) async {
        do {
            let (tmp, _) = try await URLSession.shared.download(from: url)
            let work = FileManager.default.temporaryDirectory.appendingPathComponent("NoteMarkUpdate-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let dmgPath = work.appendingPathComponent("update.dmg")
            try FileManager.default.moveItem(at: tmp, to: dmgPath)
            let mount = work.appendingPathComponent("mnt")
            try run("/usr/bin/hdiutil", ["attach", dmgPath.path, "-nobrowse", "-readonly", "-mountpoint", mount.path])
            guard let appName = try FileManager.default.contentsOfDirectory(atPath: mount.path).first(where: { $0.hasSuffix(".app") }) else {
                throw URLError(.cannotOpenFile)
            }
            let source = mount.appendingPathComponent(appName).path
            let dest = Bundle.main.bundlePath
            let script = """
            #!/bin/sh
            while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done
            rm -rf "\(dest)"
            /usr/bin/ditto "\(source)" "\(dest)"
            /usr/bin/hdiutil detach "\(mount.path)" -quiet
            /usr/bin/xattr -dr com.apple.quarantine "\(dest)" 2>/dev/null
            /usr/bin/open "\(dest)"
            """
            let scriptURL = work.appendingPathComponent("install.sh")
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = [scriptURL.path]
            try p.run()
            NSApp.terminate(nil)
        } catch {
            info("Update failed", "NoteMark couldn't install the update (\(error.localizedDescription)). You can download it manually.")
        }
    }

    private func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try p.run()
        p.waitUntilExit()
        if p.terminationStatus != 0 { throw URLError(.cannotOpenFile) }
    }
}
