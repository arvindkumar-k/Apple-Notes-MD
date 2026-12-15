import AppKit
import ApplicationServices

/// A small rolling log plus a report that shows which step of the pipeline works.
/// Written to ~/Library/Logs/NoteMark/.
enum Log {
    static let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/NoteMark")
    static let file = directory.appendingPathComponent("NoteMark.log")
    private static let queue = DispatchQueue(label: "notemark.log")
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    static func write(_ message: String) {
        let line = "\(formatter.string(from: Date()))  \(message)\n"
        queue.async {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if let attrs = try? FileManager.default.attributesOfItem(atPath: file.path),
               let size = attrs[.size] as? Int, size > 512_000 {
                try? FileManager.default.removeItem(at: file)
            }
            if let h = try? FileHandle(forWritingTo: file) {
                h.seekToEndOfFile()
                h.write(Data(line.utf8))
                try? h.close()
            } else {
                try? Data(line.utf8).write(to: file)
            }
        }
    }

    static func tail(_ count: Int) -> String {
        guard let s = try? String(contentsOf: file, encoding: .utf8) else { return "(no log yet)" }
        return s.split(separator: "\n").suffix(count).joined(separator: "\n")
    }
}

@MainActor
enum Diagnostics {
    static let reportURL = Log.directory.appendingPathComponent("Diagnostics.txt")

    static func report() -> String {
        var out: [String] = []
        func add(_ s: String) { out.append(s) }
        let info = Bundle.main.infoDictionary ?? [:]
        add("NoteMark \(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))")
        add("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        add("App path: \(Bundle.main.bundlePath)")
        add("")
        add("Enabled: \(Prefs.enabled)")
        add("Accessibility trusted: \(AX.isTrusted)")
        add("Watching Notes: \(MarkdownController.shared.observer.isRunning)")
        add("Text changes seen in Notes since launch: \(MarkdownController.shared.textChangesSeen)")
        add("Full Disk Access: \(Permissions.fullDiskAccess)")

        let bridge = NotesBridge.shared
        guard let notes = bridge.notesApp else {
            add("Notes is not running.")
            return out.joined(separator: "\n")
        }
        add("Notes running: pid \(notes.processIdentifier), version \(notes.bundleURL.flatMap { Bundle(url: $0)?.infoDictionary?["CFBundleShortVersionString"] as? String } ?? "?")")
        add("Notes frontmost: \(bridge.isNotesFrontmost) (frontmost is \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"))")

        let app = AXUIElementCreateApplication(notes.processIdentifier)
        var roleRef: CFTypeRef?
        let appErr = AXUIElementCopyAttributeValue(app, kAXRoleAttribute as CFString, &roleRef)
        add("AX read of Notes app: \(axError(appErr)) role=\(roleRef as? String ?? "nil")")

        if let focused = bridge.focusedElement() {
            add("Focused element: role=\(AX.role(focused) ?? "nil") subrole=\(AX.string(focused, kAXSubroleAttribute as String) ?? "nil") description=\(AX.string(focused, kAXDescriptionAttribute as String) ?? "nil")")
            let value = AX.string(focused, kAXValueAttribute as String)
            add("  value length: \(value.map { ($0 as NSString).length }.map(String.init) ?? "unreadable")")
            add("  selected range: \(AX.range(focused, kAXSelectedTextRangeAttribute as String).map { NSStringFromRange($0) } ?? "unreadable")")
            var settable: DarwinBoolean = false
            AXUIElementIsAttributeSettable(focused, kAXSelectedTextAttribute as CFString, &settable)
            add("  selected text settable: \(settable.boolValue)")
            var names: CFArray?
            AXUIElementCopyAttributeNames(focused, &names)
            add("  attributes: \((names as? [String])?.joined(separator: ", ") ?? "none")")
            var pnames: CFArray?
            AXUIElementCopyParameterizedAttributeNames(focused, &pnames)
            add("  parameterized: \((pnames as? [String])?.joined(separator: ", ") ?? "none")")
            // Walk up to show where the focus sits.
            var chain: [String] = []
            var el: AXUIElement? = focused
            for _ in 0..<6 {
                guard let e = el, let parent = AX.element(e, kAXParentAttribute as String) else { break }
                chain.append(AX.role(parent) ?? "?")
                el = parent
            }
            add("  parents: \(chain.joined(separator: " < "))")
        } else {
            var f: CFTypeRef?
            let err = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &f)
            add("Focused element: none (\(axError(err)))")
        }

        add("")
        add("Notes menu commands:")
        for cmd in NotesCommand.allKnown {
            add("  \(cmd.name): \(bridge.describeMenuItem(for: cmd))")
        }
        add("")
        add("Notes menu bar:")
        add(bridge.menuDump())
        add("")
        add("Notes window controls (open the Aa popover first to include it):")
        add(bridge.controlsDump())
        add("")
        add("Recent log:")
        add(Log.tail(80))
        return out.joined(separator: "\n")
    }

    static func axError(_ e: AXError) -> String {
        switch e {
        case .success: return "ok"
        case .apiDisabled: return "API disabled (no Accessibility permission)"
        case .cannotComplete: return "cannot complete"
        case .noValue: return "no value"
        case .attributeUnsupported: return "unsupported"
        case .notImplemented: return "not implemented"
        default: return "error \(e.rawValue)"
        }
    }

    /// Writes the report, copies it to the clipboard and shows it in Finder.
    static func saveAndReveal() {
        let text = report()
        try? FileManager.default.createDirectory(at: Log.directory, withIntermediateDirectories: true)
        try? text.write(to: reportURL, atomically: true, encoding: .utf8)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        NSWorkspace.shared.activateFileViewerSelecting([reportURL])
    }
}
