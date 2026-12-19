import AppKit
import SwiftUI
import NoteMarkCore

struct ResultRow: Identifiable, Equatable {
    enum Kind: Equatable { case note, folder, tag, command(String), createNote(String) }

    let id: String      // Notes note or folder id, "#tag", or "cmd:…"
    let title: String
    let snippets: [SearchSnippet]
    var kind: Kind = .note
    var subtitle: String = ""

    var symbol: String {
        switch kind {
        case .note: return "note.text"
        case .folder: return "folder"
        case .tag: return "number"
        case .command: return "command"
        case .createNote: return "square.and.pencil"
        }
    }
}

@MainActor
final class SearchModel: ObservableObject {
    enum Mode { case search, backlinks, palette }

    @Published var mode: Mode = .search
    @Published var query = ""
    @Published var rows: [ResultRow] = []
    @Published var selected = 0
    @Published var heading = ""
    @Published var message: String?
    @Published var showFullDiskButton = false
    @Published var loading = false
    /// Bumped every time the panel opens so the view refocuses the search field.
    @Published var focusRequest = 0

    var onOpen: ((ResultRow) -> Void)?
    var onClose: (() -> Void)?
    var onQueryChange: (() -> Void)?
}

/// Search (⌘S in Notes, ⌥⌘M anywhere) and backlinks (⌘R in Notes).
@MainActor
final class SearchPanel: NSObject, NSWindowDelegate {
    static let shared = SearchPanel()

    let model = SearchModel()
    private var backlinkRows: [ResultRow] = []
    private lazy var panel: FloatingPanel = {
        let p = FloatingPanel(rect: NSRect(x: 0, y: 0, width: 640, height: 440), allowsKey: true)
        p.level = .floating
        p.contentView = NSHostingView(rootView: SearchView(model: model))
        p.delegate = self
        return p
    }()

    var isVisible: Bool { panel.isVisible }

    private override init() {
        super.init()
        model.onOpen = { [weak self] row in self?.open(row) }
        model.onClose = { [weak self] in self?.hide() }
        model.onQueryChange = { [weak self] in self?.filter() }
    }

    private func present() {
        let mouse = NSEvent.mouseLocation
        let vis = NSScreen.containing(mouse)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = panel.frame.size
        let origin = NSPoint(x: vis.midX - size.width / 2, y: vis.minY + vis.height * 0.62 - size.height / 2)
        panel.setFrameOrigin(origin)
        // Remember who had focus so closing the panel hands it back.
        let front = NSWorkspace.shared.frontmostApplication
        if front?.processIdentifier != ProcessInfo.processInfo.processIdentifier { previousApp = front }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
        model.focusRequest += 1
        focusSearchField()
        // SwiftUI may build the field a moment later on first open.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            self.focusSearchField()
        }
    }

    private var previousApp: NSRunningApplication?

    /// Puts the caret in the search field.
    private func focusSearchField() {
        guard let root = panel.contentView, let field = Self.firstTextField(in: root) else { return }
        if panel.firstResponder !== field.currentEditor() {
            panel.makeFirstResponder(field)
        }
    }

    private static func firstTextField(in view: NSView) -> NSTextField? {
        for sub in view.subviews {
            if let tf = sub as? NSTextField, tf.isEditable { return tf }
            if let found = firstTextField(in: sub) { return found }
        }
        return nil
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        if let app = previousApp, !app.isTerminated {
            app.activate()
            // Back in Notes, put the caret in the note rather than the note list.
            if app.bundleIdentifier == NotesBridge.bundleID { Self.focusNoteSoon() }
        }
        previousApp = nil
    }

    /// Focuses the open note's body once Notes is frontmost again.
    static func focusNoteSoon(caretAtEnd: Bool = false, delays: [UInt64] = [120, 300, 700]) {
        Task { @MainActor in
            for ms in delays {
                try? await Task.sleep(nanoseconds: ms * 1_000_000)
                guard NotesBridge.shared.isNotesFrontmost else { continue }
                if NotesBridge.shared.focusNoteBody(caretAtEnd: caretAtEnd) { return }
            }
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        // The user clicked somewhere else: don't pull focus back to the old app.
        previousApp = nil
        hide()
    }

    // MARK: Search

    func showSearch() {
        model.mode = .search
        model.heading = "Search Notes"
        model.message = nil
        model.showFullDiskButton = false
        model.selected = 0
        filter()
        present()
        model.loading = NotesLibrary.shared.cachedNotes.isEmpty
        NotesLibrary.shared.refreshIndex { [weak self] notes, error in
            guard let self else { return }
            self.model.loading = false
            if notes.isEmpty, error != nil {
                self.model.message = "NoteMark couldn't read your notes. Allow it under System Settings › Privacy & Security › Automation › NoteMark › Notes."
            }
            if self.model.mode == .search { self.filter() }
        }
    }

    private func filter() {
        switch model.mode {
        case .search:
            let notes = NotesLibrary.shared.cachedNotes
            let hits = NoteSearch.search(notes, query: model.query)
            var rows = hits.prefix(200).map { ResultRow(id: $0.note.id, title: $0.note.title, snippets: $0.snippets) }
            // Last row: make a note titled with what was typed.
            let title = model.query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !title.isEmpty && !notes.contains(where: { $0.title.caseInsensitiveCompare(title) == .orderedSame }) {
                rows.append(ResultRow(id: "new:" + title, title: "Create note “\(title)”", snippets: [],
                                      kind: .createNote(title), subtitle: "New Note"))
            }
            model.rows = rows
            // Notes' own tags are only readable from its database.
            let wantsTags = NoteSearch.words(in: model.query).contains { $0.count > 1 && $0.hasPrefix("#") }
            if wantsTags && hits.isEmpty && !BacklinkStore.hasFullDiskAccess {
                model.message = Self.tagHint
                model.showFullDiskButton = true
            } else if model.message == Self.tagHint {
                model.message = nil
                model.showFullDiskButton = false
            }
        case .palette:
            model.rows = paletteRows()
        case .backlinks:
            let q = model.query.lowercased()
            model.rows = q.isEmpty ? backlinkRows : backlinkRows.filter { $0.title.lowercased().contains(q) }
        }
        model.selected = min(model.selected, max(model.rows.count - 1, 0))
    }

    private static let tagHint = "To search Notes' own #tags, allow Full Disk Access for NoteMark (Notes keeps tags in its database, not in the note text)."

    // MARK: Jump palette (⌘J)

    private var folders: [NoteRecord] = []

    func showPalette() {
        model.mode = .palette
        model.query = ""
        model.heading = ""
        model.message = nil
        model.showFullDiskButton = false
        model.selected = 0
        filter()
        present()
        NotesLibrary.shared.refreshFolders { [weak self] f in
            self?.folders = f
            if self?.model.mode == .palette { self?.filter() }
        }
        NotesLibrary.shared.refreshIndex { [weak self] _, _ in
            if self?.model.mode == .palette { self?.filter() }
        }
    }

    private func paletteRows() -> [ResultRow] {
        let q = model.query
        let notes = NotesLibrary.shared.cachedNotes
        let byID = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var rows: [(Int, Int, ResultRow)] = [] // (score, group order, row)

        let recents = Prefs.recentNoteIDs.compactMap { byID[$0] }
        let recentIDs = Set(recents.map(\.id))
        for (i, n) in recents.enumerated() {
            let s = Palette.score(n.title, query: q)
            if s > 0 { rows.append((s * 10 + 5, i, ResultRow(id: n.id, title: n.title, snippets: [], subtitle: "Recent"))) }
        }
        if !q.isEmpty {
            for n in notes where !recentIDs.contains(n.id) {
                let s = Palette.score(n.title, query: q)
                if s > 0 { rows.append((s * 10, 100, ResultRow(id: n.id, title: n.title, snippets: [], subtitle: "Note"))) }
            }
        }
        for f in folders {
            let s = Palette.score(f.title, query: q)
            if s > 0 { rows.append((s * 10 + (q.isEmpty ? 0 : 1), 200, ResultRow(id: f.id, title: f.title, snippets: [], kind: .folder, subtitle: "Folder"))) }
        }
        for t in Palette.tags(in: notes).prefix(50) {
            let s = Palette.score(t.tag, query: q.hasPrefix("#") ? String(q.dropFirst()) : q)
            if s > 0 { rows.append((s * 10 + (q.hasPrefix("#") ? 8 : 0), 300, ResultRow(id: "#" + t.tag, title: "#" + t.tag, snippets: [], kind: .tag, subtitle: "\(t.count) notes"))) }
        }
        var commands: [(String, String)] = [("newnote", "New Note"), ("search", "Search Notes"), ("backlinks", "Show Backlinks"), ("settings", "NoteMark Settings"), ("cheatsheet", "Markdown Cheat Sheet")]
        for p in Priority.allCases { commands.append(("priority\(p.rawValue)", "\(p.marker) \(p.name) items")) }
        for c in commands {
            let s = Palette.score(c.1, query: q)
            if s > 0 { rows.append((s * 10 - 1, 400, ResultRow(id: "cmd:" + c.0, title: c.1, snippets: [], kind: .command(c.0), subtitle: "Command"))) }
        }
        let sorted = q.isEmpty ? rows.sorted { $0.1 < $1.1 } : rows.sorted { $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 > $1.0 }
        return sorted.prefix(150).map { $0.2 }
    }

    static func remember(noteID: String) {
        Prefs.recentNoteIDs = [noteID] + Prefs.recentNoteIDs.filter { $0 != noteID }
    }

    // MARK: Backlinks

    func showBacklinks() {
        model.mode = .backlinks
        model.query = ""
        model.rows = []
        backlinkRows = []
        model.heading = "Backlinks"
        model.message = nil
        model.showFullDiskButton = false
        model.loading = true
        present()

        guard BacklinkStore.hasFullDiskAccess else {
            model.loading = false
            model.message = "Backlinks read the Notes database, which needs Full Disk Access for NoteMark. Everything else works without it."
            model.showFullDiskButton = true
            return
        }
        Task { @MainActor in
            guard let id = await NotesLibrary.shared.currentNoteID(), let pk = Backlinks.primaryKey(fromNoteID: id) else {
                model.loading = false
                model.message = "Open a note in Notes first."
                return
            }
            let result = await Task.detached { () -> Result<(title: String, links: [BacklinkStore.Link]), Error> in
                Result { try BacklinkStore.backlinks(toPrimaryKey: pk) }
            }.value
            model.loading = false
            switch result {
            case .success(let r):
                model.heading = "Notes linking to “\(r.title)”"
                backlinkRows = r.links.compactMap { link in
                    Backlinks.noteID(sibling: id, primaryKey: link.primaryKey).map { ResultRow(id: $0, title: link.title, snippets: []) }
                }
                if backlinkRows.isEmpty { model.message = "No notes link to this note yet." }
                filter()
            case .failure(let error):
                model.message = error.localizedDescription
            }
        }
    }

    private func open(_ row: ResultRow) {
        switch row.kind {
        case .note:
            previousApp = nil
            hide()
            Self.remember(noteID: row.id)
            NotesLibrary.shared.show(noteID: row.id)
            Self.focusNoteSoon(delays: [300, 600, 1000])
        case .createNote(let title):
            previousApp = nil
            hide()
            NotesLibrary.shared.createNote(title: title) { id in
                if let id { Self.remember(noteID: id) } else { NSSound.beep() }
                Self.focusNoteSoon(caretAtEnd: true, delays: [200, 500, 900])
                NotesLibrary.shared.refreshIndex()
            }
        case .folder:
            previousApp = nil
            hide()
            NotesLibrary.shared.show(folderID: row.id)
        case .tag:
            model.mode = .search
            model.heading = "Search Notes"
            model.query = row.title
            filter()
        case .command(let c):
            switch c {
            case "search": model.query = ""; showSearch()
            case "newnote":
                let title = model.query.lowercased().hasPrefix("new") ? "" : model.query
                previousApp = nil; hide()
                NotesLibrary.shared.createNote(title: title.isEmpty ? "New Note" : title) { _ in
                    Self.focusNoteSoon(caretAtEnd: true, delays: [200, 500, 900])
                }
            case let c where c.hasPrefix("priority"):
                if let p = Int(c.dropFirst("priority".count)).flatMap(Priority.init(rawValue:)) {
                    model.mode = .search
                    model.heading = "Search Notes"
                    model.query = p.searchToken
                    filter()
                }
            case "backlinks": showBacklinks()
            case "settings": previousApp = nil; hide(); NoteMarkMain.delegate?.openSettings(.general)
            case "cheatsheet": previousApp = nil; hide(); NoteMarkMain.delegate?.openSettings(.cheatSheet)
            default: hide()
            }
        }
    }
}

struct SearchView: View {
    @ObservedObject var model: SearchModel
    @FocusState private var focused: Bool

    private var placeholder: String {
        switch model.mode {
        case .search: return "Search every note…"
        case .palette: return "Jump to a note, folder, #tag or command…"
        case .backlinks: return "Filter backlinks…"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: model.mode == .search ? "magnifyingglass" : model.mode == .palette ? "arrow.right.circle" : "arrow.uturn.backward")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                TextField("", text: $model.query, prompt: Text(placeholder).foregroundStyle(Theme.muted))
                    .textFieldStyle(.plain)
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.paper)
                    .focused($focused)
                    .onSubmit { openSelected() }
                    .onChange(of: model.query) { _, _ in model.onQueryChange?() }
                if model.loading { ProgressView().controlSize(.small).tint(Theme.gold) }
            }
            .padding(16)
            Rectangle().fill(Theme.line).frame(height: 1)
            if !model.heading.isEmpty && model.mode == .backlinks {
                Text(model.heading).font(.headline).foregroundStyle(Theme.paper)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.top, 10)
            }
            if let message = model.message {
                VStack(spacing: 10) {
                    Text(message).multilineTextAlignment(.center).foregroundStyle(Theme.muted)
                    if model.showFullDiskButton {
                        Button("Open Full Disk Access Settings") { Permissions.openFullDiskAccessSettings() }
                            .tint(Theme.gold)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(model.rows.enumerated()), id: \.element.id) { index, row in
                            RowView(row: row, selected: index == model.selected)
                                .id(row.id)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) { model.onOpen?(row) }
                                .onTapGesture { model.selected = index }
                        }
                    }
                    .padding(8)
                }
                .scrollIndicators(.never)
                .onChange(of: model.selected) { _, i in
                    if model.rows.indices.contains(i) { proxy.scrollTo(model.rows[i].id) }
                }
            }
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack {
                Text(model.mode == .search ? "\(model.rows.filter { $0.kind == .note }.count) notes" : model.mode == .palette ? "\(model.rows.count) results" : "\(model.rows.count) backlinks")
                Spacer()
                Text("↩ open   ↑↓ move   esc back to note")
            }
            .font(Theme.mono)
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 16).padding(.vertical, 9)
        }
        .frame(width: 640, height: 440)
        .noteMarkCard(radius: 14)
        .onAppear { focused = true }
        .onChange(of: model.focusRequest) { _, _ in focused = true }
        .onKeyPress(.downArrow) { model.selected = min(model.selected + 1, max(model.rows.count - 1, 0)); return .handled }
        .onKeyPress(.upArrow) { model.selected = max(model.selected - 1, 0); return .handled }
        .onKeyPress(.escape) { model.onClose?(); return .handled }
        .onExitCommand { model.onClose?() }
    }

    private func openSelected() {
        guard model.rows.indices.contains(model.selected) else { return }
        model.onOpen?(model.rows[model.selected])
    }
}

private struct RowView: View {
    let row: ResultRow
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Image(systemName: row.symbol)
                    .foregroundStyle(selected ? Theme.onSelection : Theme.gold)
                    .frame(width: 16)
                Text(row.title.isEmpty ? "Untitled" : row.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(selected ? Theme.onSelection : Theme.paper)
                    .lineLimit(1)
                Spacer()
                if !row.subtitle.isEmpty {
                    Text(row.subtitle).font(Theme.mono).foregroundStyle(selected ? Theme.onSelection.opacity(0.7) : Theme.muted)
                }
            }
            ForEach(row.snippets, id: \.self) { s in
                Text(highlighted(s)).font(.system(size: 12)).lineLimit(1).padding(.leading, 24)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.selection : Color.clear))
    }

    private func highlighted(_ s: SearchSnippet) -> AttributedString {
        var out = AttributedString(s.text)
        out.foregroundColor = selected ? Theme.onSelection.opacity(0.75) : Theme.muted
        let ns = s.text as NSString
        for r in s.matches where r.upperBound <= ns.length {
            guard let range = Range(r, in: s.text), let ar = Range(range, in: out) else { continue }
            out[ar].foregroundColor = selected ? Theme.onSelection : Theme.paper
            out[ar].backgroundColor = selected ? Color.white.opacity(0.6) : Theme.gold.opacity(0.35)
        }
        return out
    }
}
