import AppKit
import SwiftUI
import NoteMarkCore

struct ResultRow: Identifiable, Equatable {
    let id: String      // Notes note id
    let title: String
    let snippets: [SearchSnippet]
}

@MainActor
final class SearchModel: ObservableObject {
    enum Mode { case search, backlinks }

    @Published var mode: Mode = .search
    @Published var query = ""
    @Published var rows: [ResultRow] = []
    @Published var selected = 0
    @Published var heading = ""
    @Published var message: String?
    @Published var showFullDiskButton = false
    @Published var loading = false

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
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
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
            let hits = NoteSearch.search(NotesLibrary.shared.cachedNotes, query: model.query)
            model.rows = hits.prefix(200).map { ResultRow(id: $0.note.id, title: $0.note.title, snippets: $0.snippets) }
        case .backlinks:
            let q = model.query.lowercased()
            model.rows = q.isEmpty ? backlinkRows : backlinkRows.filter { $0.title.lowercased().contains(q) }
        }
        model.selected = min(model.selected, max(model.rows.count - 1, 0))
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
        hide()
        NotesLibrary.shared.show(noteID: row.id)
    }
}

struct SearchView: View {
    @ObservedObject var model: SearchModel
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: model.mode == .search ? "magnifyingglass" : "arrow.uturn.backward")
                    .foregroundStyle(.secondary)
                TextField(model.mode == .search ? "Search every note…" : "Filter backlinks…", text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 20))
                    .focused($focused)
                    .onSubmit { openSelected() }
                    .onChange(of: model.query) { _, _ in model.onQueryChange?() }
                if model.loading { ProgressView().controlSize(.small) }
            }
            .padding(16)
            Divider()
            if !model.heading.isEmpty && model.mode == .backlinks {
                Text(model.heading).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.top, 10)
            }
            if let message = model.message {
                VStack(spacing: 10) {
                    Text(message).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    if model.showFullDiskButton {
                        Button("Open Full Disk Access Settings") { Permissions.openFullDiskAccessSettings() }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            ScrollViewReader { proxy in
                List(selection: Binding(get: { model.rows.indices.contains(model.selected) ? model.rows[model.selected].id : nil },
                                        set: { id in if let i = model.rows.firstIndex(where: { $0.id == id }) { model.selected = i } })) {
                    ForEach(model.rows) { row in
                        RowView(row: row)
                            .tag(row.id)
                            .id(row.id)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { model.onOpen?(row) }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .onChange(of: model.selected) { _, i in
                    if model.rows.indices.contains(i) { proxy.scrollTo(model.rows[i].id) }
                }
            }
            HStack {
                Text(model.mode == .search ? "\(model.rows.count) notes" : "\(model.rows.count) backlinks")
                Spacer()
                Text("↩ open   ↑↓ move   esc close")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .frame(width: 640, height: 440)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.1)))
        .onAppear { focused = true }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(row.title.isEmpty ? "Untitled" : row.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            ForEach(row.snippets, id: \.self) { s in
                Text(highlighted(s)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }

    private func highlighted(_ s: SearchSnippet) -> AttributedString {
        let ns = NSMutableAttributedString(string: s.text)
        for r in s.matches where r.upperBound <= ns.length {
            ns.addAttribute(.backgroundColor, value: NSColor.systemYellow.withAlphaComponent(0.45), range: r)
            ns.addAttribute(.foregroundColor, value: NSColor.labelColor, range: r)
        }
        return (try? AttributedString(ns, including: \.appKit)) ?? AttributedString(s.text)
    }
}
