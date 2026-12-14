import AppKit
import Carbon.HIToolbox
import NoteMarkCore

/// Watches typing in Notes and turns Markdown into Notes formatting.
///
/// NoteMark doesn't read the keyboard. It listens for Accessibility
/// notifications from Notes (text and selection changes), which only needs
/// permission to control Notes itself.
@MainActor
final class MarkdownController {
    static let shared = MarkdownController()

    let observer = NotesObserver()
    private let bridge = NotesBridge.shared
    private var busy = false
    private(set) var textChangesSeen = 0
    /// Fallback when Notes doesn't report fonts: set while a code block we created is open.
    private var codeBlockOpen = false
    private var lastText: NSString = ""
    private var notesShortcuts: [HotKey] = []
    private var selectionTask: Task<Void, Never>?
    private var mouseMonitor: Any?
    private var started = false

    private init() {
        observer.onValueChanged = { [weak self] el in self?.valueChanged(el) }
        observer.onSelectionChanged = { [weak self] el in self?.selectionChanged(el) }
        observer.onFocusChanged = { [weak self] in self?.focusChanged() }
    }

    @discardableResult
    func start() -> Bool {
        if !started {
            started = true
            mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { _ in
                MainActor.assumeIsolated { MarkdownController.shared.mouseDown() }
            }
            let nc = NSWorkspace.shared.notificationCenter
            for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification] {
                nc.addObserver(forName: name, object: nil, queue: .main) { _ in
                    MainActor.assumeIsolated { MarkdownController.shared.updateShortcuts() }
                }
            }
            NotificationCenter.default.addObserver(forName: .prefsChanged, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { MarkdownController.shared.updateShortcuts() }
            }
        }
        observer.start()
        refreshSnapshot()
        updateShortcuts()
        return observer.isRunning || bridge.notesApp == nil
    }

    // MARK: ⌘S / ⌘R inside Notes

    /// Shortcuts that only exist while Notes is the frontmost app.
    func updateShortcuts() {
        let want = Prefs.enabled && Prefs.searchShortcuts && bridge.isNotesFrontmost
        if want && notesShortcuts.isEmpty {
            notesShortcuts = [
                HotKey(keyCode: kVK_ANSI_S, modifiers: cmdKey) { SearchPanel.shared.showSearch() },
                HotKey(keyCode: kVK_ANSI_R, modifiers: cmdKey) { SearchPanel.shared.showBacklinks() },
            ]
        } else if !want && !notesShortcuts.isEmpty {
            notesShortcuts.forEach { $0.unregister() }
            notesShortcuts.removeAll()
        }
    }

    // MARK: Notes notifications

    private func refreshSnapshot() {
        lastText = bridge.textState()?.text ?? ""
    }

    private func focusChanged() {
        refreshSnapshot()
        if SlashMenu.shared.isVisible { SlashMenu.shared.hide() }
    }

    private func mouseDown() {
        let p = NSEvent.mouseLocation
        if FormatBar.shared.isVisible && !FormatBar.shared.contains(p) && !FormatBar.shared.isEditingLink { FormatBar.shared.hide() }
        if SlashMenu.shared.isVisible && !SlashMenu.shared.contains(p) { SlashMenu.shared.hide() }
    }

    private func valueChanged(_ element: AXUIElement) {
        guard let state = bridge.textState() else { return }
        let old = lastText
        lastText = state.text
        guard Prefs.enabled, !busy else { return }
        textChangesSeen += 1

        if SlashMenu.shared.isVisible {
            SlashMenu.shared.refreshQuery()
            return
        }
        if FormatBar.shared.isVisible && !FormatBar.shared.isEditingLink { FormatBar.shared.hide() }

        // Only react to a single character typed just before the caret.
        let caret = state.selection.location
        guard state.selection.length == 0, caret >= 1, caret <= state.text.length,
              state.text.length == old.length + 1 else { return }
        let ctx = min(caret - 1, 24)
        if ctx > 0 {
            let r = NSRange(location: caret - 1 - ctx, length: ctx)
            guard r.upperBound <= old.length, old.substring(with: r) == state.text.substring(with: r) else { return }
        }
        let typed = state.text.substring(with: NSRange(location: caret - 1, length: 1))
        guard typed.count == 1, let ch = typed.first else { return }

        if ch == "\n" || ch == "\r" || ch == "\u{2028}" {
            Log.write("return typed")
            Task { @MainActor in await self.returnPressed() }
        } else if MarkdownRules.triggerCharacters.contains(ch) {
            Log.write("trigger \"\(ch)\"")
            Task { @MainActor in await self.typed(ch) }
        }
    }

    private func selectionChanged(_ element: AXUIElement) {
        guard Prefs.enabled else { return }
        if SlashMenu.shared.isVisible { SlashMenu.shared.refreshQuery() }
        guard Prefs.formatBar, !busy, !FormatBar.shared.isEditingLink else { return }
        selectionTask?.cancel()
        selectionTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled, !self.busy else { return }
            guard let state = self.bridge.textState(), state.selection.length > 0,
                  let rect = self.bridge.bounds(for: state.selection, in: state.element) else {
                if FormatBar.shared.isVisible && !FormatBar.shared.isEditingLink { FormatBar.shared.hide() }
                return
            }
            FormatBar.shared.show(above: rect, selection: state.selection, element: state.element)
        }
    }

    // MARK: Typing

    private func typed(_ ch: Character) async {
        guard let state = bridge.textState(), state.selection.length == 0 else { return }
        let caret = state.selection.location
        guard let pp = MarkdownRules.paragraphPrefix(in: state.text, caret: caret) else { return }
        let para = pp.paragraph
        let prefix = pp.prefix

        Log.write("paragraph before caret: \"\(prefix.suffix(40))\"")
        if ch == " ", Prefs.lineMarkers, let match = MarkdownRules.lineMarker(forPrefix: prefix) {
            await applyLineMarker(match, paragraphStart: para.location, el: state.element)
            return
        }
        if ch == "/", Prefs.slashCommands, prefix == "/" || prefix.hasSuffix(" /") {
            SlashMenu.shared.show(slashLocation: caret - 1, element: state.element)
            return
        }
        if Prefs.inlineStyles, "*~=)".contains(ch), let m = MarkdownRules.inlineMatch(forPrefix: prefix) {
            let docRange = NSRange(location: para.location + m.range.location, length: m.range.length)
            await applyInline(m, docRange: docRange, el: state.element)
        }
    }

    private func applyLineMarker(_ match: LineMarkerMatch, paragraphStart: Int, el: AXUIElement) async {
        busy = true
        defer { busy = false; refreshSnapshot() }
        let markerRange = NSRange(location: paragraphStart, length: match.length)
        switch match.action {
        case .block(let format, let checked):
            bridge.replace(markerRange, with: "", in: el)
            bridge.press(.block(format))
            if checked { bridge.press(.markChecked) }
            if format == .monostyled { codeBlockOpen = true }
        case .divider:
            insertDivider(replacing: markerRange, el: el)
        }
    }

    /// Uses Notes' own divider when it has one, otherwise a line of box-drawing characters.
    private func insertDivider(replacing range: NSRange, el: AXUIElement) {
        if bridge.canResolve(.insertDivider) {
            bridge.replace(range, with: "", in: el)
            if bridge.press(.insertDivider) { return }
        }
        bridge.replace(range, with: MarkdownRules.dividerText + "\n", in: el)
    }

    private func applyInline(_ m: InlineMatch, docRange: NSRange, el: AXUIElement) async {
        busy = true
        defer { busy = false; refreshSnapshot() }
        if case .link(let url) = m.kind, bridge.canResolve(.pasteAsMarkdown) {
            // Let Notes parse the link itself.
            bridge.replace(docRange, with: "", in: el)
            bridge.paste(plain: "[\(m.text)](\(url))", using: .pasteAsMarkdown)
            return
        }
        bridge.replace(docRange, with: m.text, in: el)
        let inner = NSRange(location: docRange.location, length: (m.text as NSString).length)
        switch m.kind {
        case .style(let style):
            bridge.select(inner, in: el)
            let cmd = NotesCommand.inline(style)
            let ok = bridge.press(cmd)
            bridge.select(NSRange(location: inner.upperBound, length: 0), in: el)
            // Turn the style off again so the next words are typed plain.
            if ok && style != .highlight { bridge.press(cmd) }
        case .link(let url):
            await bridge.addLink(url: url, range: inner, in: el)
        }
    }

    /// Return on an empty line inside a code block leaves the block.
    private func returnPressed() async {
        guard Prefs.lineMarkers, let state = bridge.textState(), state.selection.length == 0 else { return }
        let caret = state.selection.location
        let text = state.text
        let current = text.paragraphRange(for: NSRange(location: caret, length: 0))
        guard current.location > 0 else { return }
        let previous = text.paragraphRange(for: NSRange(location: current.location - 1, length: 0))
        let prevContent = text.substring(with: previous).trimmingCharacters(in: .newlines)
        guard prevContent.isEmpty else { return }
        let mono = bridge.isMonospaced(at: previous.location, in: state.element) ?? codeBlockOpen
        guard mono else { return }
        busy = true
        defer { busy = false; refreshSnapshot() }
        // Undo the new line, then switch the empty line to Body.
        bridge.replace(NSRange(location: current.location - 1, length: 1), with: "", in: state.element)
        bridge.press(.body)
        codeBlockOpen = false
    }

    // MARK: Slash menu

    func runSlash(_ command: SlashCommand, slashLocation: Int, el: AXUIElement) async {
        guard let state = bridge.textState() else { return }
        busy = true
        defer { busy = false; refreshSnapshot() }
        let caret = state.selection.location
        if caret > slashLocation {
            bridge.replace(NSRange(location: slashLocation, length: caret - slashLocation), with: "", in: el)
        }
        switch command.action {
        case .block(let format):
            bridge.press(.block(format))
            if format == .monostyled { codeBlockOpen = true }
        case .divider:
            let sel = AX.range(el, kAXSelectedTextRangeAttribute as String) ?? NSRange(location: slashLocation, length: 0)
            insertDivider(replacing: NSRange(location: sel.location, length: 0), el: el)
        case .insertDate:
            bridge.insert(MarkdownRules.expandTemplate("{{date}}"), in: el)
        case .linkNote:
            // Typing ">>" opens Notes' own note-link picker.
            bridge.typeText(">")
            bridge.typeText(">")
        case .insertTime:
            bridge.insert(MarkdownRules.expandTemplate("{{time}}"), in: el)
        case .template(let noteID):
            guard let html = await NotesLibrary.shared.body(ofNote: noteID) else { NSSound.beep(); return }
            let expanded = MarkdownRules.expandTemplate(html)
            bridge.paste(html: expanded, plain: expanded)
        }
    }
}
