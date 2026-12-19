import AppKit
import SwiftUI

/// Hold ⌘ on its own in Notes and the cheat sheet appears; let go and it disappears.
///
/// NoteMark doesn't read the keyboard, so this polls the modifier state
/// (which needs no permission) a few times a second, and only while Notes is
/// the frontmost app. ⌘ pressed together with another key or a click never counts.
@MainActor
final class CheatSheetHUD {
    static let shared = CheatSheetHUD()

    /// How long ⌘ has to be held alone.
    private let holdTime: TimeInterval = 0.9
    private var timer: Timer?
    private var commandDownAt: Date?
    /// Set once ⌘ is used for a shortcut; cleared when ⌘ is released.
    private var usedAsShortcut = false
    private var shown = false

    private lazy var panel: FloatingPanel = {
        let view = ClickThroughHostingView(rootView: CheatSheetHUDView())
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        let p = FloatingPanel(rect: NSRect(origin: .zero, size: size), allowsKey: false)
        p.level = .floating
        p.ignoresMouseEvents = true
        p.contentView = view
        return p
    }()

    private init() {}

    func start() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { CheatSheetHUD.shared.update() }
        }
        NotificationCenter.default.addObserver(forName: .prefsChanged, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { CheatSheetHUD.shared.update() }
        }
        update()
    }

    /// Polls only while it can matter.
    func update() {
        let want = Prefs.enabled && Prefs.holdCommandCheatSheet && NotesBridge.shared.isNotesFrontmost
        if want, timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                MainActor.assumeIsolated { CheatSheetHUD.shared.tick() }
            }
        } else if !want {
            timer?.invalidate()
            timer = nil
            commandDownAt = nil
            hide()
        }
    }

    private func tick() {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        let others: CGEventFlags = [.maskShift, .maskAlternate, .maskControl, .maskSecondaryFn]
        let commandAlone = flags.contains(.maskCommand) && flags.intersection(others).isEmpty
        guard commandAlone else {
            commandDownAt = nil
            usedAsShortcut = false
            hide()
            return
        }
        let now = Date()
        if commandDownAt == nil { commandDownAt = now }
        let held = now.timeIntervalSince(commandDownAt!)
        // Any key or click since ⌘ went down means it's a shortcut, not a hold.
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let sinceClick = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown)
        if sinceKey < held + 0.1 || sinceClick < held + 0.1 { usedAsShortcut = true }
        guard !usedAsShortcut, NotesBridge.shared.isNotesFrontmost, !SearchPanel.shared.isVisible else {
            hide()
            return
        }
        if held >= holdTime { show() }
    }

    private func show() {
        guard !shown else { return }
        shown = true
        let mouse = NSEvent.mouseLocation
        let vis = NSScreen.containing(mouse)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: vis.midX - size.width / 2, y: vis.midY - size.height / 2))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1
        }
    }

    private func hide() {
        guard shown else { return }
        shown = false
        panel.orderOut(nil)
    }
}

private struct CheatSheetHUDView: View {
    private var rows: [(String, String)] { CheatSheet.rows }

    var body: some View {
        let half = (rows.count + 1) / 2
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("NoteMark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.gold)
                Spacer()
                Text("release ⌘ to close").font(Theme.mono).foregroundStyle(Theme.muted)
            }
            HStack(alignment: .top, spacing: 28) {
                column(Array(rows[..<half]))
                column(Array(rows[half...]))
            }
        }
        .padding(20)
        .frame(width: 900)
        .noteMarkCard(radius: 14)
    }

    private func column(_ items: [(String, String)]) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
            ForEach(items.indices, id: \.self) { i in
                GridRow {
                    Text(items[i].0).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.gold)
                    Text(items[i].1).font(.system(size: 12)).foregroundStyle(Theme.paper).lineLimit(2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
