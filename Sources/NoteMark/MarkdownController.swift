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
                HotKey(keyCode: kVK_ANSI_J, modifiers: cmdKey) { SearchPanel.shared.showPalette() },
                // ⌃⌘1/2/3 mark the line ‼️ / ❗️ / ⬇️ (same key again removes it), ⌃⌘0 clears.
                HotKey(keyCode: kVK_ANSI_1, modifiers: cmdKey | controlKey) { MarkdownController.shared.setPriority(.high) },
                HotKey(keyCode: kVK_ANSI_2, modifiers: cmdKey | controlKey) { MarkdownController.shared.setPriority(.medium) },
                HotKey(keyCode: kVK_ANSI_3, modifiers: cmdKey | controlKey) { MarkdownController.shared.setPriority(.low) },
                HotKey(keyCode: kVK_ANSI_0, modifiers: cmdKey | controlKey) { MarkdownController.shared.setPriority(nil) },
            ]
        } else if !want && !notesShortcuts.isEmpty {
            notesShortcuts.forEach { $0.unregister() }
            notesShortcuts.removeAll()
        }
    }

    // MARK: Priority markers

    /// Puts ‼️ / ❗️ / ⬇️ at the start of the line with the caret, or removes it.
    func setPriority(_ priority: Priority?) {
        guard !busy else { return }
        busy = true
        defer { busy = false; refreshSnapshot() }
        applyPriority(priority)
    }

    private func applyPriority(_ priority: Priority?) {
        guard let state = bridge.textState() else { NSSound.beep(); return }
        let caret = min(state.selection.location, state.text.length)
        let lineRange = state.text.lineRange(for: NSRange(location: caret, length: 0))
        var line = state.text.substring(with: lineRange)
        if line.hasSuffix("\n") { line.removeLast() }
        let edit = Priority.edit(line: line, to: priority)
        guard edit.range.length > 0 || !edit.replacement.isEmpty else { return }
        let target = NSRange(location: lineRange.location + edit.range.location, length: edit.range.length)
        bridge.replace(target, with: edit.replacement, in: state.element)
        let delta = (edit.replacement as NSString).length - edit.range.length
        let newCaret = caret >= target.upperBound ? caret + delta : max(target.location, min(caret, target.location + (edit.replacement as NSString).length))
        bridge.select(NSRange(location: max(0, newCaret), length: state.selection.length), in: state.element)
    }

    // MARK: Notes notifications

    private func refreshSnapshot() {
        lastText = bridge.textState()?.text ?? ""
    }

    private var recentTask: Task<Void, Never>?

    private func focusChanged() {
        refreshSnapshot()
        if SlashMenu.shared.isVisible { SlashMenu.shared.hide() }
        // Remember which note is open, for the ⌘J palette's recents.
        recentTask?.cancel()
        recentTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled, self.bridge.isNotesFrontmost,
                  let id = await NotesLibrary.shared.currentNoteID() else { return }
            SearchPanel.remember(noteID: id)
        }
    }

    private func mouseDown() {
        let p = NSEvent.mouseLocation
        if FormatBar.shared.isVisible && !FormatBar.shared.contains(p) { FormatBar.shared.hide() }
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
            if SlashMenu.shared.isVisible { return }
        }
        if FormatBar.shared.isVisible && !FormatBar.shared.isEditingLink { FormatBar.shared.hide() }

        let caret = state.selection.location
        let delta = state.text.length - old.length
        guard state.selection.length == 0, caret >= 1, caret <= state.text.length, delta >= 1 else { return }

        // Several characters at once: a paste. A bare URL becomes a titled link.
        if delta > 1 {
            guard Prefs.titledLinks, caret >= delta else { return }
            let range = NSRange(location: caret - delta, length: delta)
            let pasted = state.text.substring(with: range)
            if LinkTools.isBareURL(pasted) {
                let url = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                Task { @MainActor in await self.titleLink(url: url, range: range, el: state.element) }
            }
            return
        }

        // Otherwise only react to a single character typed just before the caret.
        let ctx = min(caret - 1, 24)
        if ctx > 0 {
            let r = NSRange(location: caret - 1 - ctx, length: ctx)
            guard r.upperBound <= old.length, old.substring(with: r) == state.text.substring(with: r) else { return }
        }
        let typed = state.text.substring(with: NSRange(location: caret - 1, length: 1))
        guard typed.count == 1, let ch = typed.first else { return }

        if ch == "\n" || ch == "\r" || ch == "\u{2028}" {
            Log.write("return typed")
            Task { @MainActor in
                if Prefs.reminders { await self.createReminderIfNeeded() }
                await self.returnPressed()
            }
        } else if Prefs.emoji, ch.isLetter || ch.isNumber || ch == "_",
                  let pp = MarkdownRules.paragraphPrefix(in: state.text, caret: caret),
                  let q = EmojiCatalog.typingQuery(inPrefix: pp.prefix) {
            SlashMenu.shared.showEmoji(colonLocation: pp.paragraph.location + q.colon, query: q.query, element: state.element)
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
            FormatBar.shared.show(above: self.formatBarAnchor(selectionRect: rect, state: state),
                                  selection: state.selection, element: state.element)
        }
    }

    /// Where the format bar should sit: just above the mouse pointer when the
    /// selection was made with the mouse, otherwise above the end of the selection.
    private func formatBarAnchor(selectionRect rect: NSRect, state: NoteTextState) -> NSRect {
        let mouse = NSEvent.mouseLocation
        if rect.insetBy(dx: -40, dy: -24).contains(mouse) {
            return NSRect(x: mouse.x - 1, y: mouse.y + 6, width: 2, height: 2)
        }
        let end = NSRange(location: max(state.selection.location, NSMaxRange(state.selection) - 1), length: 1)
        if let last = bridge.bounds(for: end, in: state.element), last.width > 0 || last.height > 0 {
            return last
        }
        return rect
    }

    // MARK: Typing

    private func typed(_ ch: Character) async {
        guard let state = bridge.textState(), state.selection.length == 0 else { return }
        let caret = state.selection.location
        guard let pp = MarkdownRules.paragraphPrefix(in: state.text, caret: caret) else { return }
        let para = pp.paragraph
        let prefix = pp.prefix

        Log.write("checking paragraph (\(prefix.count) characters before caret)")
        if ch == " ", Prefs.lineMarkers, let match = MarkdownRules.lineMarker(forPrefix: prefix) {
            await applyLineMarker(match, paragraphStart: para.location, el: state.element)
            return
        }
        if ch == "/", Prefs.slashCommands, prefix == "/" || prefix.hasSuffix(" /") {
            SlashMenu.shared.show(slashLocation: caret - 1, element: state.element)
            return
        }
        if ch == ":", Prefs.emoji, let hit = EmojiCatalog.closedShortcode(inPrefix: prefix) {
            busy = true
            bridge.replace(NSRange(location: para.location + hit.range.location, length: hit.range.length), with: hit.emoji, in: state.element)
            busy = false
            refreshSnapshot()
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
            if style == .highlight {
                let colour = HighlightColor(rawValue: Prefs.inlineHighlightColor) ?? .mint
                if !(await bridge.applyHighlight(colour)) { bridge.press(.highlight) }
                bridge.select(NSRange(location: inner.upperBound, length: 0), in: el)
                return
            }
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

    // MARK: Pasted links

    /// Replaces a pasted bare URL with a link whose text is the page title.
    private func titleLink(url: String, range: NSRange, el: AXUIElement) async {
        guard let title = await LinkTitleFetcher.title(for: url) else { return }
        // Only if the URL is still where it was pasted.
        guard let state = bridge.textState(), range.upperBound <= state.text.length,
              state.text.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines) == url else { return }
        busy = true
        defer { busy = false; refreshSnapshot() }
        Log.write("titled link: \(title)")
        if bridge.canResolve(.pasteAsMarkdown) {
            bridge.replace(range, with: "", in: el)
            bridge.paste(plain: LinkTools.markdownLink(title: title, url: url), using: .pasteAsMarkdown)
        } else {
            bridge.replace(range, with: title, in: el)
            await bridge.addLink(url: url, range: NSRange(location: range.location, length: (title as NSString).length), in: el)
        }
    }

    // MARK: Reminders

    /// After Return, a line ending in "@tomorrow 3pm" becomes an Apple Reminder.
    private func createReminderIfNeeded() async {
        guard let state = bridge.textState(), state.selection.length == 0 else { return }
        let text = state.text
        let current = text.paragraphRange(for: NSRange(location: state.selection.location, length: 0))
        guard current.location > 0 else { return }
        let previous = text.paragraphRange(for: NSRange(location: current.location - 1, length: 0))
        let line = text.substring(with: previous)
        guard let req = ReminderParser.parse(line), let due = ReminderService.date(from: req.when) else { return }
        let noteTitle = text.substring(with: text.paragraphRange(for: NSRange(location: 0, length: 0)))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard await ReminderService.shared.add(title: req.title, due: due.date, hasTime: due.hasTime, noteTitle: noteTitle) else { return }
        busy = true
        defer { busy = false; refreshSnapshot() }
        let label = " ⏰ " + ReminderService.label(for: due.date, hasTime: due.hasTime)
        bridge.replace(NSRange(location: previous.location + req.tokenRange.location, length: req.tokenRange.length), with: label, in: state.element)
        // Put the caret back on the new line.
        if let s = bridge.textState() {
            let delta = (label as NSString).length - req.tokenRange.length
            bridge.select(NSRange(location: min(state.selection.location + delta, s.text.length), length: 0), in: state.element)
        }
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
        case .insertEmoji(let emoji):
            bridge.insert(emoji, in: el)
        case .callout(let emoji):
            bridge.press(.blockQuote)
            bridge.insert(emoji + " ", in: el)
        case .collapseAll:
            bridge.press(.collapseAll)
        case .expandAll:
            bridge.press(.expandAll)
        case .emojiPicker:
            if !bridge.press(.emojiAndSymbols) { NSApp.orderFrontCharacterPalette(nil) }
        case .linkNote:
            // Typing ">>" opens Notes' own note-link picker.
            bridge.typeText(">")
            bridge.typeText(">")
        case .insertTime:
            bridge.insert(MarkdownRules.expandTemplate("{{time}}"), in: el)
        case .template(let noteID):
            guard let html = await NotesLibrary.shared.body(ofNote: noteID) else { NSSound.beep(); return }
            let expanded = MarkdownRules.expandTemplate(html)
            // Without a charset the pasteboard reads the HTML as Latin-1 and
            // emoji come out as "ðŸ˜ƒ".
            bridge.paste(html: TemplateHTML.pasteable(expanded), plain: Self.plainText(fromHTML: expanded))
        case .priority(let p):
            applyPriority(p)
        }
    }

    /// The text of an HTML fragment, for the pasteboard's plain-text flavour.
    static func plainText(fromHTML html: String) -> String {
        let data = Data(TemplateHTML.pasteable(html).utf8)
        let attr = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html,
                                                                 .characterEncoding: String.Encoding.utf8.rawValue],
                                           documentAttributes: nil)
        return attr?.string ?? html
    }
}
