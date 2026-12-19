import AppKit
import ApplicationServices
import NoteMarkCore

/// A Notes menu command, found by its keyboard shortcut (works in every
/// language and keyboard layout) or, failing that, by its English title.
struct NotesCommand: Hashable {
    let name: String
    /// Shortcut character as Notes shows it in its menu, e.g. "T".
    let key: String?
    /// AXMenuItemCmdModifiers bit mask: 0 = ⌘, 1 = ⇧⌘, 2 = ⌥⌘.
    let modifiers: Int
    let titles: [String]
    /// When set, the item must sit in a submenu with one of these titles.
    let parentTitles: [String]

    init(_ name: String, key: String?, modifiers: Int = 0, titles: [String], parentTitles: [String] = []) {
        self.name = name
        self.key = key
        self.modifiers = modifiers
        self.titles = titles
        self.parentTitles = parentTitles
    }

    static let title = NotesCommand("Title", key: "T", modifiers: 1, titles: ["Title"])
    static let heading = NotesCommand("Heading", key: "H", modifiers: 1, titles: ["Heading"])
    static let subheading = NotesCommand("Subheading", key: "J", modifiers: 1, titles: ["Subheading"])
    static let body = NotesCommand("Body", key: "B", modifiers: 1, titles: ["Body"])
    static let monostyled = NotesCommand("Monostyled", key: "M", modifiers: 1, titles: ["Monostyled"])
    static let bulleted = NotesCommand("Bulleted List", key: "7", modifiers: 1, titles: ["Bulleted List"])
    static let dashed = NotesCommand("Dashed List", key: "8", modifiers: 1, titles: ["Dashed List"])
    static let numbered = NotesCommand("Numbered List", key: "9", modifiers: 1, titles: ["Numbered List"])
    static let checklist = NotesCommand("Checklist", key: "L", modifiers: 1, titles: ["Checklist"])
    static let markChecked = NotesCommand("Mark as Checked", key: "U", modifiers: 1, titles: ["Mark as Checked", "Check Item"])
    static let blockQuote = NotesCommand("Block Quote", key: "'", modifiers: 0, titles: ["Block Quote", "Increase Quote Level", "Quote"])
    static let table = NotesCommand("Table", key: "T", modifiers: 2, titles: ["Table"])
    static let bold = NotesCommand("Bold", key: "B", modifiers: 0, titles: ["Bold"])
    static let italic = NotesCommand("Italic", key: "I", modifiers: 0, titles: ["Italic"])
    static let underline = NotesCommand("Underline", key: "U", modifiers: 0, titles: ["Underline"])
    static let strikethrough = NotesCommand("Strikethrough", key: nil, titles: ["Strikethrough"])
    static let addLink = NotesCommand("Add Link", key: "K", modifiers: 0, titles: ["Add Link…", "Add Link...", "Add Link", "Edit Link…"])
    static let paste = NotesCommand("Paste", key: "V", modifiers: 0, titles: ["Paste"])
    static let highlight = NotesCommand("Highlight", key: nil, titles: ["Highlight"])
    static let collapseAll = NotesCommand("Collapse All Sections", key: nil, titles: ["Collapse All Sections"])
    static let expandAll = NotesCommand("Expand All Sections", key: nil, titles: ["Expand All Sections"])
    static let emojiAndSymbols = NotesCommand("Emoji & Symbols", key: nil, titles: ["Emoji & Symbols", "Emoji &amp; Symbols"])
    /// Newer Notes versions (macOS 27) have these natively.
    static let insertDivider = NotesCommand("Insert Divider Line", key: nil, titles: ["Insert Divider Line", "Insert Divider"])
    static let pasteAsMarkdown = NotesCommand("Paste as Markdown", key: nil, titles: ["Paste as Markdown"])

    static func highlightColor(_ color: HighlightColor) -> NotesCommand {
        NotesCommand("Highlight \(color.rawValue)", key: nil, titles: [color.rawValue], parentTitles: ["Highlight"])
    }

    static func block(_ f: BlockFormat) -> NotesCommand {
        switch f {
        case .title: return .title
        case .heading: return .heading
        case .subheading: return .subheading
        case .body: return .body
        case .checklist: return .checklist
        case .monostyled: return .monostyled
        case .blockQuote: return .blockQuote
        case .bulletedList: return .bulleted
        case .dashedList: return .dashed
        case .numberedList: return .numbered
        case .table: return .table
        }
    }

    static func inline(_ s: InlineStyle) -> NotesCommand {
        switch s {
        case .bold: return .bold
        case .italic: return .italic
        case .strikethrough: return .strikethrough
        case .highlight: return .highlight
        }
    }

    static let allKnown: [NotesCommand] = [.title, .heading, .subheading, .body, .monostyled, .bulleted, .dashed, .numbered,
                                           .checklist, .markChecked, .blockQuote, .table, .bold, .italic, .underline,
                                           .strikethrough, .addLink, .paste, .highlight, .insertDivider, .pasteAsMarkdown]
        + HighlightColor.allCases.map { NotesCommand.highlightColor($0) }

    /// Commands checked by the health monitor.
    static let essential: [NotesCommand] = [.title, .heading, .subheading, .body, .checklist, .monostyled, .bold, .italic]
}

enum HighlightColor: String, CaseIterable {
    case purple = "Purple", pink = "Pink", orange = "Orange", mint = "Mint", blue = "Blue"

    /// The same colours Notes shows in its highlight colour menu.
    var swatch: NSColor {
        func c(_ hex: Int) -> NSColor {
            NSColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        switch self {
        case .purple: return c(0xCC4CEB)
        case .pink: return c(0xEB526A)
        case .orange: return c(0xF09C4F)
        case .mint: return c(0x6BD9C6)
        case .blue: return c(0x4D95F8)
        }
    }
}

/// The state of the note text view that has keyboard focus.
struct NoteTextState {
    let element: AXUIElement
    let text: NSString
    let selection: NSRange
}

/// Everything that talks to the Notes app: reading text, editing it, and
/// pressing Notes' own menu items so formatting is real Notes formatting.
@MainActor
final class NotesBridge {
    static let shared = NotesBridge()
    nonisolated static let bundleID = "com.apple.Notes"
    /// Marks events NoteMark posts itself so the key monitor ignores them.
    static let syntheticEventTag: Int64 = 0x4E4D_4B21

    private var menuCache: [NotesCommand: AXUIElement] = [:]
    private var cachedPID: pid_t = 0

    var notesApp: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).first
    }

    var isNotesFrontmost: Bool {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.bundleID
    }

    private func appElement() -> AXUIElement? {
        guard let app = notesApp else { return nil }
        if app.processIdentifier != cachedPID {
            cachedPID = app.processIdentifier
            menuCache.removeAll()
        }
        return AXUIElementCreateApplication(app.processIdentifier)
    }

    // MARK: Text

    func focusedElement() -> AXUIElement? {
        guard let app = appElement() else { return nil }
        return AX.element(app, kAXFocusedUIElementAttribute as String)
    }

    /// The note body, if it has keyboard focus.
    func focusedTextArea() -> AXUIElement? {
        guard let el = focusedElement(), AX.role(el) == (kAXTextAreaRole as String) else { return nil }
        return el
    }

    /// Puts keyboard focus in the open note's body (not the note list or the
    /// search field), keeping the caret where it was, or at `caretAtEnd`.
    @discardableResult
    func focusNoteBody(caretAtEnd: Bool = false) -> Bool {
        guard let app = appElement() else { return false }
        if let el = focusedTextArea() {
            if caretAtEnd, let len = AX.number(el, kAXNumberOfCharactersAttribute as String) {
                select(NSRange(location: len, length: 0), in: el)
            }
            return true
        }
        let window = AX.element(app, kAXFocusedWindowAttribute as String) ?? AX.element(app, kAXMainWindowAttribute as String)
        guard let window else { return false }
        // The note editor is the biggest text area in the window.
        var best: (AXUIElement, CGFloat)?
        for el in all(in: window) where AX.role(el) == (kAXTextAreaRole as String) {
            var size = CGSize.zero
            if let v = AX.copy(el, kAXSizeAttribute as String), CFGetTypeID(v) == AXValueGetTypeID() {
                _ = AXValueGetValue(v as! AXValue, .cgSize, &size)
            }
            let area = size.width * size.height
            if best == nil || area > best!.1 { best = (el, area) }
        }
        guard let el = best?.0 else { return false }
        let ok = AX.set(el, kAXFocusedAttribute as String, kCFBooleanTrue)
        if caretAtEnd, let len = AX.number(el, kAXNumberOfCharactersAttribute as String) {
            select(NSRange(location: len, length: 0), in: el)
        }
        Log.write("focusNoteBody: \(ok)")
        return ok
    }

    func textState() -> NoteTextState? {
        guard let focused = focusedElement() else {
            Log.write("textState: no focused element in Notes")
            return nil
        }
        guard AX.role(focused) == (kAXTextAreaRole as String) else {
            Log.write("textState: focused element is \(AX.role(focused) ?? "nil"), not a text area")
            return nil
        }
        guard let el = focusedTextArea(),
              let value = AX.string(el, kAXValueAttribute as String),
              let sel = AX.range(el, kAXSelectedTextRangeAttribute as String) else {
            Log.write("textState: couldn't read the note text or selection")
            return nil
        }
        return NoteTextState(element: el, text: value as NSString, selection: sel)
    }

    @discardableResult
    func select(_ range: NSRange, in el: AXUIElement) -> Bool {
        guard let v = AX.axRange(range) else { return false }
        return AX.set(el, kAXSelectedTextRangeAttribute as String, v)
    }

    /// Replaces `range` with `string`, keeping Notes' undo stack intact.
    @discardableResult
    func replace(_ range: NSRange, with string: String, in el: AXUIElement) -> Bool {
        guard select(range, in: el) else { return false }
        if AX.set(el, kAXSelectedTextAttribute as String, string as CFString) {
            Log.write("replace \(NSStringFromRange(range)) via AX: ok")
            return true
        }
        Log.write("replace \(NSStringFromRange(range)) via AX failed; using keystrokes")
        // Fallback: delete with real keystrokes, then type the replacement.
        select(range, in: el)
        if range.length > 0 { postKey(51) }
        if !string.isEmpty { typeText(string) }
        return true
    }

    func insert(_ string: String, in el: AXUIElement) {
        let sel = AX.range(el, kAXSelectedTextRangeAttribute as String) ?? NSRange(location: 0, length: 0)
        replace(sel, with: string, in: el)
    }

    func selectedText(in el: AXUIElement) -> String? {
        AX.string(el, kAXSelectedTextAttribute as String)
    }

    func bounds(for range: NSRange, in el: AXUIElement) -> NSRect? {
        AX.bounds(el, for: range)
    }

    /// Whether the text at `location` uses a monospaced font (a Monostyled block).
    func isMonospaced(at location: Int, in el: AXUIElement) -> Bool? {
        guard let param = AX.axRange(NSRange(location: location, length: 1)),
              let v = AX.parameterized(el, kAXAttributedStringForRangeParameterizedAttribute as String, param),
              let attr = v as? NSAttributedString, attr.length > 0 else { return nil }
        let attrs = attr.attributes(at: 0, effectiveRange: nil)
        let fontKey = kAXFontTextAttribute.takeUnretainedValue() as String
        let nameKey = kAXFontNameKey.takeUnretainedValue() as String
        guard let font = attrs[NSAttributedString.Key(fontKey)] as? [String: Any],
              let name = font[nameKey] as? String else { return nil }
        let n = name.lowercased()
        return n.contains("mono") || n.contains("menlo") || n.contains("courier")
    }

    // MARK: Menu commands

    @discardableResult
    func press(_ command: NotesCommand) -> Bool {
        for attempt in 0..<2 {
            if let item = menuItem(for: command) {
                if AX.bool(item, kAXEnabledAttribute as String) == false {
                    Log.write("press \(command.name): menu item is disabled")
                    return false
                }
                if AX.press(item) { Log.write("press \(command.name): ok"); return true }
            }
            if attempt == 0 { menuCache.removeAll() }
        }
        Log.write("press \(command.name): menu item not found")
        HealthMonitor.shared.reportFailure(command.name)
        return false
    }

    func describeMenuItem(for command: NotesCommand) -> String {
        guard let item = menuItem(for: command) else { return "NOT FOUND" }
        let title = AX.string(item, kAXTitleAttribute as String) ?? "?"
        let key = AX.string(item, kAXMenuItemCmdCharAttribute as String) ?? ""
        let mods = AX.number(item, kAXMenuItemCmdModifiersAttribute as String) ?? 0
        let enabled = AX.bool(item, kAXEnabledAttribute as String) ?? false
        return "found \"\(title)\" key=\(key) mods=\(mods) enabled=\(enabled)"
    }

    /// Text outline of Notes' menus (two levels deep) for the diagnostics report.
    func menuDump() -> String {
        guard let app = appElement(), let bar = AX.element(app, kAXMenuBarAttribute as String) else {
            return "  (menu bar unreadable)"
        }
        var lines: [String] = []
        func walk(_ el: AXUIElement, depth: Int) {
            guard depth < 12 else { return }
            for child in AX.children(el) {
                let role = AX.role(child)
                if role == (kAXMenuItemRole as String) || role == (kAXMenuBarItemRole as String) {
                    let title = AX.string(child, kAXTitleAttribute as String) ?? ""
                    if !title.isEmpty {
                        let key = AX.string(child, kAXMenuItemCmdCharAttribute as String) ?? ""
                        let mods = AX.number(child, kAXMenuItemCmdModifiersAttribute as String) ?? 0
                        let shortcut = key.isEmpty ? "" : "  [\(key) mods=\(mods)]"
                        lines.append(String(repeating: "  ", count: depth / 2 + 1) + title + shortcut)
                        if lines.count > 600 { return }
                    }
                }
                walk(child, depth: depth + 1)
            }
        }
        walk(bar, depth: 0)
        return lines.joined(separator: "\n")
    }

    func canResolve(_ command: NotesCommand) -> Bool {
        menuItem(for: command) != nil
    }

    func invalidateMenuCache() { menuCache.removeAll() }

    private func menuItem(for command: NotesCommand) -> AXUIElement? {
        if let cached = menuCache[command] { return cached }
        guard let app = appElement(), let bar = AX.element(app, kAXMenuBarAttribute as String) else { return nil }
        var byKey: AXUIElement?
        var byTitle: AXUIElement?

        func visit(_ el: AXUIElement, parentTitle: String?, depth: Int) {
            // Submenus nest deep (menu bar › Format › Font › Highlight › colour), so allow plenty of levels.
            guard depth < 12, byKey == nil else { return }
            for child in AX.children(el) {
                let role = AX.role(child)
                if role == (kAXMenuItemRole as String) || role == (kAXMenuBarItemRole as String) {
                    let title = AX.string(child, kAXTitleAttribute as String) ?? ""
                    if role == (kAXMenuItemRole as String) {
                        let parentOK = command.parentTitles.isEmpty
                            || command.parentTitles.contains { (parentTitle ?? "").localizedCaseInsensitiveContains($0) }
                        if parentOK, let key = command.key,
                           let ch = AX.string(child, kAXMenuItemCmdCharAttribute as String),
                           ch.caseInsensitiveCompare(key) == .orderedSame,
                           (AX.number(child, kAXMenuItemCmdModifiersAttribute as String) ?? 0) == command.modifiers {
                            byKey = child
                            return
                        }
                        if parentOK, byTitle == nil,
                           command.titles.contains(where: { $0.caseInsensitiveCompare(title) == .orderedSame }) {
                            byTitle = child
                        }
                    }
                    visit(child, parentTitle: title, depth: depth + 1)
                } else {
                    // AXMenu container: keep the title of the item that owns it.
                    visit(child, parentTitle: parentTitle, depth: depth + 1)
                }
            }
        }
        visit(bar, parentTitle: nil, depth: 0)
        let found = byKey ?? byTitle
        if let found { menuCache[command] = found }
        return found
    }

    // MARK: Highlight colours

    /// Roles that can be pressed to pick something.
    private static let pressableRoles: Set<String> = ["AXButton", "AXMenuButton", "AXPopUpButton", "AXRadioButton",
                                                      "AXCheckBox", "AXMenuItem", "AXCell"]

    private func label(_ el: AXUIElement) -> String {
        [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXIdentifierAttribute]
            .compactMap { AX.string(el, $0 as String) }
            .joined(separator: " | ")
    }

    /// Breadth-first search through Notes' windows (and open menus).
    private func find(in root: AXUIElement, maxNodes: Int = 4000, where match: (AXUIElement) -> Bool) -> AXUIElement? {
        var queue: [AXUIElement] = [root]
        var seen = 0
        while !queue.isEmpty && seen < maxNodes {
            let el = queue.removeFirst()
            seen += 1
            if match(el) { return el }
            queue.append(contentsOf: AX.children(el))
        }
        return nil
    }

    private func colourElement(_ color: HighlightColor, in root: AXUIElement) -> AXUIElement? {
        let name = color.rawValue.lowercased()
        return find(in: root) { el in
            guard let role = AX.role(el), Self.pressableRoles.contains(role) else { return false }
            let l = self.label(el).lowercased()
            return l == name || l.hasPrefix(name + " ") || l.contains(name + " highlight") || l.contains("| " + name)
        }
    }

    /// All elements under `root` (breadth first, capped).
    private func all(in root: AXUIElement, maxNodes: Int = 3000) -> [AXUIElement] {
        var out: [AXUIElement] = []
        var queue: [AXUIElement] = [root]
        while !queue.isEmpty && out.count < maxNodes {
            let el = queue.removeFirst()
            out.append(el)
            queue.append(contentsOf: AX.children(el))
        }
        return out
    }

    private func describe(_ el: AXUIElement) -> String {
        "\(AX.role(el) ?? "?")[\(label(el))]"
    }

    /// Applies one of Notes' five highlight colours to the selection.
    /// Notes 4.13 has a single "Highlight" menu item; the colours live in the Aa
    /// text-styles popover (a highlighter button plus a colour dot that opens a
    /// colour menu). NoteMark opens the popover, picks the colour from the dot's
    /// menu, presses the highlighter, then closes the popover again.
    func applyHighlight(_ color: HighlightColor) async -> Bool {
        if canResolve(.highlightColor(color)), press(.highlightColor(color)) { return true }
        if await HighlightShortcuts.run(color) { return true }
        // Driving the Aa panel needs system-wide input access, which macOS 27 only
        // grants with full protection override. Without it, fall back to Notes'
        // plain Highlight item (Notes' current colour) instead of opening the panel.
        guard CGPreflightPostEventAccess() else {
            Log.write("highlight: no shortcut \"\(HighlightShortcuts.name(for: color))\"; using Notes' current highlight colour")
            return false
        }
        guard let app = appElement() else { return false }
        let window = AX.element(app, kAXFocusedWindowAttribute as String) ?? app

        func isPressable(_ el: AXUIElement) -> Bool {
            guard let role = AX.role(el) else { return false }
            return Self.pressableRoles.contains(role)
        }
        // 1. Open the Aa popover.
        guard let styles = find(in: window, where: { el in
            guard isPressable(el) else { return false }
            let l = self.label(el).lowercased()
            return l.contains("text style") || l.contains("textstyle") || l == "aa" || l.hasPrefix("format |") || l == "format"
        }) else {
            Log.write("highlight: couldn't find the Aa text-styles button")
            return false
        }
        AX.press(styles)
        try? await Task.sleep(nanoseconds: 350_000_000)

        func popoverOpen() -> Bool { find(in: app, where: { AX.role($0) == "AXPopover" }) != nil }
        func closePopover() async {
            // Pressing the Aa button again toggles the popover closed; Esc is the last resort.
            guard popoverOpen() else { return }
            if let pop = find(in: app, where: { AX.role($0) == "AXPopover" }) {
                AXUIElementPerformAction(pop, kAXCancelAction as CFString)
            }
            try? await Task.sleep(nanoseconds: 150_000_000)
            if popoverOpen() { AX.press(styles); try? await Task.sleep(nanoseconds: 150_000_000) }
            if popoverOpen() { postKey(53); Log.write("highlight: closed the popover with Esc") }
        }

        guard let popover = find(in: app, where: { AX.role($0) == "AXPopover" }) else {
            Log.write("highlight: the text-styles popover didn't open")
            return false
        }
        let controls = all(in: popover).filter(isPressable)
        Log.write("highlight: popover controls: " + controls.map(describe).joined(separator: ", "))

        // 2. Find the highlighter and the colour dot next to it.
        let highlighter = controls.first { el in
            let l = self.label(el).lowercased()
            return l.contains("highlight") && !l.contains("color") && !l.contains("colour")
        }
        var dot = controls.first { el in
            let l = self.label(el).lowercased()
            return l.contains("color") || l.contains("colour")
                || HighlightColor.allCases.contains { l.contains($0.rawValue.lowercased()) }
        }
        if dot == nil, let h = highlighter, let i = controls.firstIndex(where: { CFEqual($0, h) }), i + 1 < controls.count {
            dot = controls[i + 1] // the dot sits right after the highlighter
        }

        // 3. Pick the colour from the dot's menu. The menu may hang under the dot,
        // under Notes' app element, or appear as a small window; it can take a moment.
        var picked = false
        if let dot {
            let before = Set(AX.children(app).map { CFHash($0) })
            var actions: CFArray?
            AXUIElementCopyActionNames(dot, &actions)
            let names = (actions as? [String]) ?? []
            Log.write("highlight: colour button actions: \(names.joined(separator: ", "))")
            // Notes' colour dot exposes no accessibility actions (AXPress fails with
            // -25200), so open its menu with a real click at the dot's position.
            let clicked = click(dot)
            Log.write("highlight: clicked the colour button: \(clicked)")
            let colourNames = Set(HighlightColor.allCases.map { $0.rawValue.lowercased() })
            func isColourItem(_ el: AXUIElement) -> Bool {
                guard let role = AX.role(el), Self.pressableRoles.contains(role) || role == "AXStaticText" else { return false }
                let l = self.label(el).lowercased()
                return colourNames.contains { l == $0 || l.hasPrefix($0 + " ") || l.hasPrefix($0 + " |") }
            }
            var items: [AXUIElement] = []
            var roots: [AXUIElement] = []
            for _ in 0..<12 {
                try? await Task.sleep(nanoseconds: 60_000_000)
                roots = AX.children(dot).filter { AX.role($0) == (kAXMenuRole as String) }
                roots += AX.children(app).filter { el in
                    let role = AX.role(el)
                    return role == (kAXMenuRole as String) || (role == (kAXWindowRole as String) && !before.contains(CFHash(el)))
                }
                if let pop = find(in: app, where: { AX.role($0) == "AXPopover" }) {
                    roots += all(in: pop, maxNodes: 400).filter { AX.role($0) == (kAXMenuRole as String) }
                }
                items = roots.flatMap { all(in: $0, maxNodes: 200) }.filter(isColourItem)
                if items.count >= 5 { break }
            }
            Log.write("highlight: menu roots: " + roots.map(describe).joined(separator: ", "))
            Log.write("highlight: colour items: " + items.map(describe).joined(separator: ", "))
            let name = color.rawValue.lowercased()
            if let item = items.first(where: { self.label($0).lowercased().hasPrefix(name) }) {
                // A static-text label isn't pressable itself; press its parent row.
                let target = AX.role(item) == "AXStaticText" ? (AX.element(item, kAXParentAttribute as String) ?? item) : item
                picked = AX.press(target)
            } else if items.isEmpty {
                // Unlabelled rows: pick by position, in Notes' order Purple, Pink, Orange, Mint, Blue.
                let rows = roots.flatMap { all(in: $0, maxNodes: 200) }
                    .filter { AX.role($0) == (kAXMenuItemRole as String) }
                    .filter { !self.label($0).lowercased().contains("recentitem") }
                if rows.count == 5 || rows.count == 6, let idx = HighlightColor.allCases.firstIndex(of: color) {
                    picked = AX.press(rows[idx + rows.count - 5])
                }
            }
            if !picked {
                Log.write("highlight: \(color.rawValue) not found in the colour menu")
                postKey(53) // close the colour menu if it is open
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
        } else {
            Log.write("highlight: no colour control in the popover")
        }

        // 4. Choosing a colour may only set it; if the text still has no highlight, press the highlighter.
        if picked {
            Log.write("highlight: picked \(color.rawValue)")
            if hasHighlight() == false, let h = highlighter {
                Log.write("highlight: colour set but not applied; pressing the highlighter")
                AX.press(h)
            }
        } else if let h = highlighter {
            AX.press(h)
        }
        try? await Task.sleep(nanoseconds: 150_000_000)
        await closePopover()
        return picked
    }

    /// Clicks the centre of an element with a real mouse event, then puts the pointer back.
    private func click(_ el: AXUIElement) -> Bool {
        guard let pv = AX.copy(el, kAXPositionAttribute as String), let sv = AX.copy(el, kAXSizeAttribute as String),
              CFGetTypeID(pv) == AXValueGetTypeID(), CFGetTypeID(sv) == AXValueGetTypeID() else { return false }
        var pos = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sv as! AXValue, .cgSize, &size)
        guard size.width > 0, size.height > 0 else { return false }
        let target = CGPoint(x: pos.x + size.width / 2, y: pos.y + size.height / 2) // AX and CGEvent share top-left coordinates
        let saved = CGEvent(source: nil)?.location
        let src = CGEventSource(stateID: .hidSystemState)
        let viaHID = CGPreflightPostEventAccess()
        for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
            guard let e = CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: target, mouseButton: .left) else { return false }
            e.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            if viaHID { e.post(tap: .cghidEventTap) } else if let pid = notesApp?.processIdentifier { e.postToPid(pid) }
            usleep(30_000)
        }
        Log.write("highlight: click posted \(viaHID ? "system-wide" : "to Notes") at \(Int(target.x)),\(Int(target.y))")
        if let saved { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { CGWarpMouseCursorPosition(saved) } }
        return true
    }

    /// The highlight colour of the selected text, or nil when it isn't highlighted.
    func selectionHighlightColor() -> NSColor? {
        guard let el = focusedTextArea(), let sel = AX.range(el, kAXSelectedTextRangeAttribute as String) else {
            Log.write("highlight: read-back: no focused text or selection"); return nil
        }
        // A collapsed caret right after highlighted text: look at the character before it.
        let probe = sel.length > 0 ? NSRange(location: sel.location, length: min(sel.length, 40))
                                   : NSRange(location: max(0, sel.location - 1), length: 1)
        guard let param = AX.axRange(probe),
              let v = AX.parameterized(el, kAXAttributedStringForRangeParameterizedAttribute as String, param),
              let attr = v as? NSAttributedString, attr.length > 0 else {
            Log.write("highlight: read-back: no attributed string"); return nil
        }
        var keys = Set<String>()
        var styleNames = Set<String>()
        var found: NSColor?
        attr.enumerateAttributes(in: NSRange(location: 0, length: attr.length)) { attrs, _, stop in
            for (k, value) in attrs {
                keys.insert(k.rawValue)
                if k.rawValue == "AXStyleName", let style = value as? String {
                    styleNames.insert(style)
                    let l = style.lowercased()
                    if let c = HighlightColor.allCases.first(where: { l.contains($0.rawValue.lowercased()) }) {
                        found = c.swatch; stop.pointee = true; return
                    }
                }
                let name = k.rawValue.lowercased()
                guard name.contains("background") || name.contains("highlight") || name.contains("emphasis") else { continue }
                let obj = value as AnyObject
                if CFGetTypeID(obj) == CGColor.typeID { found = NSColor(cgColor: obj as! CGColor) }
                else if let c = obj as? NSColor { found = c }
                if found != nil { stop.pointee = true; return }
            }
        }
        if let found {
            Log.write("highlight: read-back colour \(found.hexString ?? "?") → \(HighlightColor.nearest(to: found)?.rawValue ?? "unmatched")")
        } else {
            Log.write("highlight: read-back found no colour; attributes: \(keys.sorted().joined(separator: ", ")); style names: \(styleNames.sorted().joined(separator: " / "))")
        }
        return found
    }

    /// Opens Notes' Aa text-styles panel, where the user can pick a highlight colour.
    /// Returns a check for whether the panel is still open.
    @discardableResult
    func openTextStyles() -> (() -> Bool)? {
        guard let app = appElement() else { return nil }
        let window = AX.element(app, kAXFocusedWindowAttribute as String) ?? app
        guard let styles = find(in: window, where: { el in
            guard let role = AX.role(el), Self.pressableRoles.contains(role) else { return false }
            let l = self.label(el).lowercased()
            return l.contains("text style") || l.contains("textstyle") || l == "aa" || l.hasPrefix("format |") || l == "format"
        }) else {
            Log.write("highlight: couldn't find the Aa text-styles button")
            return nil
        }
        AX.press(styles)
        return { [weak self] in self?.find(in: app, where: { AX.role($0) == "AXPopover" }) != nil }
    }

    /// Whether the selected text has a background colour; nil when Notes doesn't say.
    private func hasHighlight() -> Bool? {
        guard let el = focusedTextArea(), let sel = AX.range(el, kAXSelectedTextRangeAttribute as String), sel.length > 0,
              let param = AX.axRange(NSRange(location: sel.location, length: 1)),
              let v = AX.parameterized(el, kAXAttributedStringForRangeParameterizedAttribute as String, param),
              let attr = v as? NSAttributedString, attr.length > 0 else { return nil }
        let key = NSAttributedString.Key(kAXBackgroundColorTextAttribute.takeUnretainedValue() as String)
        return attr.attribute(key, at: 0, effectiveRange: nil) != nil
    }

    /// Pressable controls in Notes' front window, for the diagnostics report.
    func controlsDump() -> String {
        guard let app = appElement() else { return "  (Notes not running)" }
        var lines: [String] = []
        var queue: [(AXUIElement, Int)] = [(app, 0)]
        var seen = 0
        while !queue.isEmpty && seen < 5000 && lines.count < 250 {
            let (el, depth) = queue.removeFirst()
            seen += 1
            if let role = AX.role(el), Self.pressableRoles.contains(role) || role == "AXPopover" || role == "AXToolbar" {
                let l = label(el)
                lines.append("  \(role) [\(l)] depth \(depth)")
            }
            if AX.role(el) == (kAXMenuBarRole as String) { continue } // menus are dumped separately
            queue.append(contentsOf: AX.children(el).map { ($0, depth + 1) })
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Pasteboard

    /// Pastes rich content through Notes' own Paste command and restores the clipboard.
    func paste(html: String? = nil, rtf: Data? = nil, plain: String, using command: NotesCommand = .paste) {
        let pb = NSPasteboard.general
        let saved: [[NSPasteboard.PasteboardType: Data]] = (pb.pasteboardItems ?? []).map { item in
            var d: [NSPasteboard.PasteboardType: Data] = [:]
            for t in item.types { if let data = item.data(forType: t) { d[t] = data } }
            return d
        }
        pb.clearContents()
        let item = NSPasteboardItem()
        if let html { item.setString(html, forType: .html) }
        if let rtf { item.setData(rtf, forType: .rtf) }
        item.setString(plain, forType: .string)
        pb.writeObjects([item])
        if !press(command) && !(command != .paste && press(.paste)) { postKey(9, flags: .maskCommand) }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            pb.clearContents()
            let items: [NSPasteboardItem] = saved.map { dict in
                let it = NSPasteboardItem()
                for (t, d) in dict { it.setData(d, forType: t) }
                return it
            }
            if !items.isEmpty { pb.writeObjects(items) }
        }
    }

    // MARK: Synthetic keys (fallback only)

    func postKey(_ keyCode: CGKeyCode, flags: CGEventFlags = []) {
        guard let pid = notesApp?.processIdentifier else { return }
        let src = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: down) else { continue }
            e.flags = flags
            e.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            e.postToPid(pid)
        }
    }

    func typeText(_ s: String) {
        guard let pid = notesApp?.processIdentifier else { return }
        let src = CGEventSource(stateID: .privateState)
        let utf16 = Array(s.utf16)
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down) else { continue }
            e.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
            e.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            e.postToPid(pid)
        }
    }

    // MARK: Links

    /// Turns the selected text into a link using Notes' own Add Link sheet.
    func addLink(url: String, range: NSRange, in el: AXUIElement) async {
        select(range, in: el)
        if press(.addLink) {
            for _ in 0..<10 {
                try? await Task.sleep(nanoseconds: 80_000_000)
                if let field = focusedElement(), AX.role(field) == (kAXTextFieldRole as String) {
                    AX.set(field, kAXValueAttribute as String, url as CFString)
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    postKey(36) // Return confirms the sheet
                    try? await Task.sleep(nanoseconds: 150_000_000)
                    select(NSRange(location: range.upperBound, length: 0), in: el)
                    return
                }
            }
            postKey(53) // close whatever opened
        }
        // Fallback: paste a rich-text link over the selection.
        var text = url
        if let value = AX.string(el, kAXValueAttribute as String) as NSString?, range.upperBound <= value.length {
            text = value.substring(with: range)
        }
        var attrs: [NSAttributedString.Key: Any] = [.link: URL(string: url) as Any]
        attrs[.font] = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let attributed = NSAttributedString(string: text, attributes: attrs)
        let rtf = try? attributed.data(from: NSRange(location: 0, length: attributed.length),
                                       documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        select(range, in: el)
        paste(rtf: rtf, plain: text)
    }
}
