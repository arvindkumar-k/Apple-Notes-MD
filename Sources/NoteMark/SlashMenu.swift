import AppKit
import Carbon.HIToolbox
import SwiftUI
import NoteMarkCore

@MainActor
final class SlashMenuModel: ObservableObject {
    @Published var items: [SlashCommand] = []
    @Published var selected = 0
    var onPick: ((SlashCommand) -> Void)?
}

/// The `/` command menu shown at the caret inside a note.
@MainActor
final class SlashMenu {
    static let shared = SlashMenu()

    private let model = SlashMenuModel()
    private lazy var panel: FloatingPanel = {
        let p = FloatingPanel(rect: NSRect(x: 0, y: 0, width: 280, height: 300))
        let host = ClickThroughHostingView(rootView: SlashMenuView(model: model))
        p.contentView = host
        return p
    }()
    enum Mode { case slash, emoji }
    private var mode: Mode = .slash
    private var trigger: String { mode == .slash ? "/" : ":" }
    private var slashLocation = 0
    private var element: AXUIElement?
    private var allCommands: [SlashCommand] = SlashCatalog.builtIn
    private var anchor: NSRect = .zero

    var isVisible: Bool { panel.isVisible }

    func contains(_ p: NSPoint) -> Bool { panel.isVisible && panel.frame.contains(p) }

    /// Emoji suggestions for `:name`, shown at the colon.
    func showEmoji(colonLocation: Int, query: String, element: AXUIElement) {
        mode = .emoji
        slashLocation = colonLocation
        self.element = element
        model.onPick = { [weak self] cmd in self?.pick(cmd) }
        anchor = NotesBridge.shared.bounds(for: NSRange(location: colonLocation, length: 1), in: element)
            ?? NSRect(origin: NSEvent.mouseLocation, size: .zero)
        apply(query: query)
    }

    func show(slashLocation: Int, element: AXUIElement) {
        mode = .slash
        self.slashLocation = slashLocation
        self.element = element
        model.onPick = { [weak self] cmd in self?.pick(cmd) }
        allCommands = SlashCatalog.builtIn + NotesLibrary.shared.cachedTemplates.map {
            SlashCatalog.templateCommand(noteID: $0.id, name: $0.title)
        }
        NotesLibrary.shared.refreshTemplates { [weak self] templates in
            guard let self, self.isVisible else { return }
            self.allCommands = SlashCatalog.builtIn + templates.map { SlashCatalog.templateCommand(noteID: $0.id, name: $0.title) }
            self.refreshQuery()
        }
        anchor = NotesBridge.shared.bounds(for: NSRange(location: slashLocation, length: 1), in: element)
            ?? NSRect(origin: NSEvent.mouseLocation, size: .zero)
        apply(query: "")
    }

    func hide() {
        panel.orderOut(nil)
        element = nil
        releaseKeys()
    }

    /// While the menu is open, the arrow keys, Return, Tab and Escape belong to it.
    /// They're claimed as hot keys, which needs no keyboard-monitoring permission.
    private var keys: [HotKey] = []

    private func grabKeys() {
        guard keys.isEmpty else { return }
        for code in [kVK_UpArrow, kVK_DownArrow, kVK_Return, kVK_ANSI_KeypadEnter, kVK_Tab, kVK_Escape] {
            let keyCode = Self.legacyCode(code)
            let isArrow = code == kVK_UpArrow || code == kVK_DownArrow
            keys.append(HotKey(keyCode: code, modifiers: 0, repeats: isArrow) { [weak self] in
                _ = self?.handleKey(keyCode)
            })
        }
    }

    private func releaseKeys() {
        keys.forEach { $0.unregister() }
        keys.removeAll()
    }

    private static func legacyCode(_ code: Int) -> Int { code }

    private func apply(query: String) {
        let items = mode == .slash ? SlashCatalog.filter(allCommands, query: query) : SlashCatalog.emojiCommands(query: query)
        guard !items.isEmpty else { hide(); return }
        model.items = items
        model.selected = 0
        let rowHeight: CGFloat = 34
        let height = min(CGFloat(items.count) * rowHeight + 12, 340)
        var frame = NSRect(x: anchor.minX, y: anchor.minY - height - 4, width: 280, height: height)
        if let vis = NSScreen.containing(anchor.origin)?.visibleFrame, frame.minY < vis.minY {
            frame.origin.y = anchor.maxY + 4 // not enough room below: open upward
        }
        panel.setFrame(frame.clamped(near: anchor.origin), display: true)
        panel.orderFrontRegardless()
        grabKeys()
    }

    /// Re-reads what was typed after `/` and filters the list.
    func refreshQuery() {
        guard isVisible, let state = NotesBridge.shared.textState() else { hide(); return }
        let caret = state.selection.location
        guard state.selection.length == 0, caret > slashLocation, slashLocation < state.text.length,
              state.text.substring(with: NSRange(location: slashLocation, length: 1)) == trigger else { hide(); return }
        let query = state.text.substring(with: NSRange(location: slashLocation + 1, length: caret - slashLocation - 1))
        if query.contains(where: { $0.isWhitespace || $0.isNewline }) { hide(); return }
        if mode == .emoji && (query.count < 2 || query.contains(":")) { hide(); return }
        apply(query: query)
    }

    /// Returns true when the key was used by the menu and must not reach Notes.
    func handleKey(_ keyCode: Int) -> Bool? {
        switch keyCode {
        case 125: // down
            // Wraps around: past the last item comes back to the first.
            guard !model.items.isEmpty else { return true }
            model.selected = (model.selected + 1) % model.items.count
            return true
        case 126: // up
            guard !model.items.isEmpty else { return true }
            model.selected = (model.selected - 1 + model.items.count) % model.items.count
            return true
        case 36, 76, 48: // return, enter, tab
            if model.items.indices.contains(model.selected) { pick(model.items[model.selected]) }
            return true
        case 53: // escape
            hide()
            return true
        case 123, 124: // left/right leave the menu
            hide()
            return false
        default:
            return false
        }
    }

    private func pick(_ cmd: SlashCommand) {
        guard let element else { hide(); return }
        let loc = slashLocation
        hide()
        Task { @MainActor in
            await MarkdownController.shared.runSlash(cmd, slashLocation: loc, el: element)
        }
    }
}

struct SlashMenuView: View {
    @ObservedObject var model: SlashMenuModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                        let selected = index == model.selected
                        HStack(spacing: 10) {
                            Group {
                                if case .insertEmoji(let e) = item.action {
                                    Text(e).font(.system(size: 18))
                                } else {
                                    Image(systemName: item.symbol)
                                        .foregroundStyle(selected ? Theme.onSelection : Theme.muted)
                                }
                            }
                            .frame(width: 22)
                            Text(item.title)
                                .font(.system(size: 14, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Theme.onSelection : Theme.paper)
                            Spacer()
                            Text(item.subtitle)
                                .font(Theme.mono)
                                .foregroundStyle(selected ? Theme.onSelection.opacity(0.75) : Theme.gold)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(selected ? Theme.selection : Color.clear)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture { model.onPick?(item) }
                        .id(index)
                    }
                }
                .padding(6)
            }
            .scrollIndicators(.never)
            .onChange(of: model.selected) { _, newValue in
                proxy.scrollTo(newValue)
            }
        }
        .noteMarkCard()
    }
}
