import AppKit

/// Notices when something stops working (often after a macOS update changes
/// Notes) and shows it in the menu bar.
@MainActor
final class HealthMonitor {
    static let shared = HealthMonitor()

    private(set) var problems: [String] = []
    private var timer: Timer?

    var isHealthy: Bool { problems.isEmpty }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { _ in
            MainActor.assumeIsolated { HealthMonitor.shared.check() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app?.bundleIdentifier == NotesBridge.bundleID else { return }
            MainActor.assumeIsolated {
                NotesBridge.shared.invalidateMenuCache()
                HealthMonitor.shared.check()
            }
        }
        check()
    }

    func check() {
        var found: [String] = []
        if !Permissions.accessibility {
            found.append("NoteMark can't control Notes. Allow it in Privacy & Security › Accessibility (on macOS 27: System & App Protection Override › Choose Apps › Notes), then reopen NoteMark.")
        } else if Prefs.enabled, NotesBridge.shared.notesApp != nil, !MarkdownController.shared.observer.isRunning {
            if !MarkdownController.shared.start() {
                found.append("NoteMark couldn't watch Notes. Try quitting and reopening it.")
            }
        }
        if Permissions.accessibility, NotesBridge.shared.notesApp != nil {
            let missing = NotesCommand.essential.filter { !NotesBridge.shared.canResolve($0) }
            if !missing.isEmpty {
                found.append("Notes menu items not found: \(missing.map(\.name).joined(separator: ", ")). A macOS update may have changed Notes.")
            }
        }
        update(found)
    }

    func reportFailure(_ name: String) {
        let msg = "“\(name)” didn't work in Notes. A macOS update may have changed Notes."
        if !problems.contains(msg) { update(problems + [msg]) }
    }

    private func update(_ new: [String]) {
        guard new != problems else { return }
        problems = new
        NotificationCenter.default.post(name: .healthChanged, object: nil)
    }
}
