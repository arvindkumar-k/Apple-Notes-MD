import AppKit
import NoteMarkCore

/// Watches typing in Notes and turns Markdown into Notes formatting.
@MainActor
final class MarkdownController {
    static let shared = MarkdownController()

    let monitor = KeyMonitor()
    private let bridge = NotesBridge.shared
    private var busy = false
    private(set) var keysSeenInNotes = 0
    /// Fallback when Notes doesn't report fonts: set while a code block we created is open.
    private var codeBlockOpen = false
    private let settleDelay: UInt64 = 35_000_000

    private init() {
        monitor.handler = { [weak self] type, event in
            self?.handle(type, event) ?? false
        }
    }

    @discardableResult
    func start() -> Bool { monitor.start() }

    // MARK: Event routing

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard Prefs.enabled else { return false }
        switch type {
        case .keyDown:
            return keyDown(event)
        case .keyUp:
            if bridge.isNotesFrontmost, event.flags.contains(.maskShift), Prefs.formatBar {
                scheduleSelectionCheck()
            }
        case .leftMouseDown:
            let p = NSEvent.mouseLocation
            if FormatBar.shared.isVisible && !FormatBar.shared.contains(p) { FormatBar.shared.hide() }
            if SlashMenu.shared.isVisible && !SlashMenu.shared.contains(p) { SlashMenu.shared.hide() }
        case .leftMouseUp:
            if bridge.isNotesFrontmost, Prefs.formatBar, !FormatBar.shared.contains(NSEvent.mouseLocation) {
                scheduleSelectionCheck()
            }
        default:
            break
        }
        return false
    }

    private func keyDown(_ event: CGEvent) -> Bool {
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags

        if SlashMenu.shared.isVisible, let swallow = SlashMenu.shared.handleKey(keyCode) {
            if !swallow { scheduleSlashRefresh() }
            return swallow
        }
        // Typing into NoteMark's own panels is not typing in a note.
        if SearchPanel.shared.isVisible || FormatBar.shared.isEditingLink { return false }
        guard bridge.isNotesFrontmost else { return false }
        keysSeenInNotes += 1
        if FormatBar.shared.isVisible && !FormatBar.shared.isEditingLink { FormatBar.shared.hide() }

        let ns = NSEvent(cgEvent: event)
        let cmd = flags.contains(.maskCommand)
        let others = flags.contains(.maskShift) || flags.contains(.maskAlternate) || flags.contains(.maskControl)
        if cmd {
            guard !others, Prefs.searchShortcuts else { return false }
            switch ns?.charactersIgnoringModifiers?.lowercased() {
            case "s":
                SearchPanel.shared.showSearch()
                return true
            case "r":
                SearchPanel.shared.showBacklinks()
                return true
            default:
                return false
            }
        }
        if flags.contains(.maskControl) { return false }

        if keyCode == 36 || keyCode == 76 { // Return / Enter
            after { await self.returnPressed() }
            return false
        }
        guard let chars = ns?.characters, let ch = chars.last else { return false }
        if MarkdownRules.triggerCharacters.contains(ch) {
            Log.write("trigger key \"\(ch)\"")
            after { await self.typed(ch) }
        }
        return false
    }

    private func after(_ work: @escaping @MainActor () async -> Void) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: settleDelay)
            guard !self.busy else { return }
            await work()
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
        defer { busy = false }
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
        defer { busy = false }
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
        defer { busy = false }
        // Undo the new line, then switch the empty line to Body.
        bridge.replace(NSRange(location: current.location - 1, length: 1), with: "", in: state.element)
        bridge.press(.body)
        codeBlockOpen = false
    }

    // MARK: Slash menu

    private func scheduleSlashRefresh() {
        after { SlashMenu.shared.refreshQuery() }
    }

    func runSlash(_ command: SlashCommand, slashLocation: Int, el: AXUIElement) async {
        guard let state = bridge.textState() else { return }
        busy = true
        defer { busy = false }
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
        case .insertTime:
            bridge.insert(MarkdownRules.expandTemplate("{{time}}"), in: el)
        case .template(let noteID):
            guard let html = await NotesLibrary.shared.body(ofNote: noteID) else { NSSound.beep(); return }
            let expanded = MarkdownRules.expandTemplate(html)
            bridge.paste(html: expanded, plain: expanded)
        }
    }

    // MARK: Format bar

    private func scheduleSelectionCheck() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            guard !self.busy, let state = self.bridge.textState() else { return }
            if state.selection.length > 0,
               let rect = self.bridge.bounds(for: state.selection, in: state.element) {
                FormatBar.shared.show(above: rect, selection: state.selection, element: state.element)
            } else {
                FormatBar.shared.hide()
            }
        }
    }
}
