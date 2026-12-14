import AppKit
import ApplicationServices

/// Watches the Notes app through Accessibility notifications instead of a
/// global keyboard tap. This only needs permission to control Notes, so it
/// works with macOS 27's per-app "Choose Apps › Notes" setting.
@MainActor
final class NotesObserver {
    var onValueChanged: ((AXUIElement) -> Void)?
    var onSelectionChanged: ((AXUIElement) -> Void)?
    var onFocusChanged: (() -> Void)?

    private var observer: AXObserver?
    private var observedPID: pid_t = 0
    private var workspaceTokens: [NSObjectProtocol] = []

    var isRunning: Bool { observer != nil && observedPID != 0 }

    func start() {
        if workspaceTokens.isEmpty {
            let nc = NSWorkspace.shared.notificationCenter
            for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didActivateApplicationNotification] {
                workspaceTokens.append(nc.addObserver(forName: name, object: nil, queue: .main) { note in
                    let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                    guard app?.bundleIdentifier == NotesBridge.bundleID else { return }
                    MainActor.assumeIsolated { MarkdownController.shared.observer.attach() }
                })
            }
            workspaceTokens.append(nc.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard app?.bundleIdentifier == NotesBridge.bundleID else { return }
                MainActor.assumeIsolated { MarkdownController.shared.observer.detach() }
            })
        }
        attach()
    }

    /// Subscribes to the running Notes process, if any.
    func attach() {
        guard let notes = NotesBridge.shared.notesApp else { detach(); return }
        let pid = notes.processIdentifier
        if observer != nil && pid == observedPID { return }
        detach()

        var obs: AXObserver?
        guard AXObserverCreate(pid, notesObserverCallback, &obs) == .success, let obs else {
            Log.write("observer: couldn't create AX observer for Notes")
            return
        }
        let app = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        var results: [String] = []
        for name in [kAXValueChangedNotification, kAXSelectedTextChangedNotification, kAXFocusedUIElementChangedNotification] {
            let err = AXObserverAddNotification(obs, app, name as CFString, refcon)
            results.append("\(name)=\(Diagnostics.axError(err))")
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
        observer = obs
        observedPID = pid
        Log.write("observer: watching Notes pid \(pid) (\(results.joined(separator: ", ")))")
    }

    func detach() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        observer = nil
        observedPID = 0
    }

    fileprivate func deliver(_ element: AXUIElement, _ name: String) {
        switch name {
        case kAXValueChangedNotification: onValueChanged?(element)
        case kAXSelectedTextChangedNotification: onSelectionChanged?(element)
        case kAXFocusedUIElementChangedNotification: onFocusChanged?()
        default: break
        }
    }
}

private func notesObserverCallback(_ observer: AXObserver, _ element: AXUIElement, _ name: CFString, _ refcon: UnsafeMutableRawPointer?) {
    guard let refcon else { return }
    let me = Unmanaged<NotesObserver>.fromOpaque(refcon).takeUnretainedValue()
    let n = name as String
    MainActor.assumeIsolated { me.deliver(element, n) }
}
