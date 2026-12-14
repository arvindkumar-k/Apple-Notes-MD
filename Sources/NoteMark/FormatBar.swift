import AppKit
import SwiftUI

@MainActor
final class FormatBarModel: ObservableObject {
    @Published var editingLink = false
    @Published var url = ""
    @Published var items: [String] = Prefs.formatBarItems
    /// Bumped to put the caret in the URL field.
    @Published var focusRequest = 0
    /// Notes' current highlight colour, as last read back from the text.
    @Published var highlightColor: NSColor? = Prefs.notesHighlightHex.flatMap(NSColor.init(hex:))
    var perform: ((FormatBarAction) -> Void)?
    var submitLink: ((String) -> Void)?
    var cancelLink: (() -> Void)?
}

enum FormatBarAction: Equatable {
    case bold, italic, underline, strikethrough, link
    case highlight, chooseColour

    var isColour: Bool { self == .highlight }

    static func isColour(_ id: String) -> Bool { FormatBarAction(id: id)?.isColour ?? false }

    init?(id: String) {
        switch id {
        case "bold": self = .bold
        case "italic": self = .italic
        case "underline": self = .underline
        case "strikethrough": self = .strikethrough
        case "link": self = .link
        case "highlight": self = .highlight
        default: return nil
        }
    }
}

/// Floating bar shown above selected text in a note.
@MainActor
final class FormatBar {
    static let shared = FormatBar()

    private let model = FormatBarModel()
    private lazy var panel: FloatingPanel = {
        let p = FloatingPanel(rect: NSRect(x: 0, y: 0, width: 360, height: 42), allowsKey: true)
        p.contentView = ClickThroughHostingView(rootView: FormatBarView(model: model))
        return p
    }()
    private var selection = NSRange(location: 0, length: 0)
    private var element: AXUIElement?

    var isVisible: Bool { panel.isVisible }
    var isEditingLink: Bool { model.editingLink }

    func contains(_ p: NSPoint) -> Bool { panel.isVisible && panel.frame.insetBy(dx: -4, dy: -4).contains(p) }

    private var buttonWidth: CGFloat {
        let colours = model.items.filter(FormatBarAction.isColour).count
        let buttons = model.items.count - colours
        let divider: CGFloat = (colours > 0 && buttons > 0) ? 13 : 0
        return CGFloat(buttons) * 32 + CGFloat(colours) * 52 + divider + 16
    }

    func show(above rect: NSRect, selection: NSRange, element: AXUIElement) {
        model.items = Prefs.formatBarItems
        guard !model.items.isEmpty else { return }
        self.selection = selection
        self.element = element
        model.editingLink = false
        model.url = ""
        model.perform = { [weak self] in self?.perform($0) }
        model.submitLink = { [weak self] in self?.finishLink($0) }
        model.cancelLink = { [weak self] in self?.cancelLink() }
        let size = NSSize(width: max(buttonWidth, 120), height: 42)
        let frame = NSRect(x: rect.midX - size.width / 2, y: rect.maxY + 8, width: size.width, height: size.height)
        panel.setFrame(frame.clamped(near: rect.origin), display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        model.editingLink = false
        panel.orderOut(nil)
    }

    private func perform(_ action: FormatBarAction) {
        let bridge = NotesBridge.shared
        guard let element else { return }
        bridge.select(selection, in: element)
        switch action {
        case .bold: bridge.press(.bold)
        case .italic: bridge.press(.italic)
        case .underline: bridge.press(.underline)
        case .strikethrough: bridge.press(.strikethrough)
        case .highlight:
            let range = selection
            Task { @MainActor in
                if !bridge.press(.highlight) { HealthMonitor.shared.reportFailure("Highlight") }
                for _ in 0..<4 { // Notes can take a moment to report the new colour
                    try? await Task.sleep(nanoseconds: 150_000_000)
                    if self.rememberHighlightColour() { break }
                }
                bridge.select(NSRange(location: range.upperBound, length: 0), in: element)
            }
            hide()
        case .chooseColour:
            hide()
            // Let the user pick in Notes' own colour menu, then learn the colour they chose.
            guard let isOpen = bridge.openTextStyles() else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 500_000_000)
                var waited = 0
                while isOpen() && waited < 120 { // up to 30 s
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    self.rememberHighlightColour()
                    waited += 1
                }
                self.rememberHighlightColour()
            }
        case .link:
            startLink()
        }
    }

    /// Reads the selection's highlight colour back from Notes and remembers it.
    @discardableResult
    private func rememberHighlightColour() -> Bool {
        guard let c = NotesBridge.shared.selectionHighlightColor(), let hex = c.hexString else { return false }
        if Prefs.notesHighlightHex != hex { Log.write("highlight: Notes' colour is now \(hex)") }
        Prefs.notesHighlightHex = hex
        model.highlightColor = c
        return true
    }

    // MARK: Link

    private func startLink() {
        model.url = NSPasteboard.general.string(forType: .string).flatMap { s in
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.hasPrefix("http://") || t.hasPrefix("https://") || t.hasPrefix("mailto:") ? t : nil
        } ?? ""
        model.editingLink = true
        let f = panel.frame
        let width: CGFloat = 380
        panel.setFrame(NSRect(x: f.midX - width / 2, y: f.minY, width: width, height: f.height).clamped(near: f.origin), display: true)
        // Take keyboard focus so typing and Esc go straight to the URL box.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        model.focusRequest += 1
        focusField()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            self.focusField()
        }
    }

    private func focusField() {
        guard let root = panel.contentView, let field = Self.firstTextField(in: root) else { return }
        panel.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    private static func firstTextField(in view: NSView) -> NSTextField? {
        for sub in view.subviews {
            if let tf = sub as? NSTextField, tf.isEditable { return tf }
            if let found = firstTextField(in: sub) { return found }
        }
        return nil
    }

    private func cancelLink() {
        hide()
        NotesBridge.shared.notesApp?.activate()
    }

    private func finishLink(_ url: String) {
        let trimmed = url.trimmingCharacters(in: .whitespaces)
        guard let element, !trimmed.isEmpty else { cancelLink(); return }
        let range = selection
        hide()
        NotesBridge.shared.notesApp?.activate()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            await NotesBridge.shared.addLink(url: trimmed, range: range, in: element)
        }
    }
}

struct FormatBarView: View {
    @ObservedObject var model: FormatBarModel
    @FocusState private var urlFocused: Bool

    private var buttons: [String] {
        model.items.filter { FormatBarAction(id: $0) != nil && !FormatBarAction.isColour($0) }
    }
    private var colours: [String] { model.items.filter(FormatBarAction.isColour) }

    var body: some View {
        HStack(spacing: 2) {
            if model.editingLink {
                Image(systemName: "link").foregroundStyle(Theme.gold).padding(.leading, 8)
                TextField("", text: $model.url, prompt: Text("https://").foregroundStyle(Theme.muted))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Theme.paper)
                    .focused($urlFocused)
                    .onSubmit { model.submitLink?(model.url) }
                    .onExitCommand { model.cancelLink?() }
                    .onKeyPress(.escape) { model.cancelLink?(); return .handled }
                    .onAppear { urlFocused = true }
                    .onChange(of: model.focusRequest) { _, _ in urlFocused = true }
                Text("esc").font(Theme.mono).foregroundStyle(Theme.muted)
                button("return", help: "Add Link") { model.submitLink?(model.url) }
            } else {
                ForEach(buttons, id: \.self) { id in
                    button(symbol(for: id), help: id.capitalized) {
                        if let a = FormatBarAction(id: id) { model.perform?(a) }
                    }
                }
                if !buttons.isEmpty && !colours.isEmpty {
                    Rectangle().fill(Theme.line).frame(width: 1, height: 20).padding(.horizontal, 6)
                }
                if !colours.isEmpty {
                    Button { model.perform?(.highlight) } label: {
                        Circle().fill(model.highlightColor.map { c in Color(nsColor: HighlightColor.nearest(to: c)?.swatch ?? c.withAlphaComponent(1)) } ?? Theme.gold)
                            .frame(width: 15, height: 15)
                            .overlay(Circle().stroke(Theme.paper.opacity(0.25)))
                            .frame(width: 26, height: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Highlight in Notes' current colour")
                    Button { model.perform?(.chooseColour) } label: {
                        Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red], center: .center))
                            .frame(width: 15, height: 15)
                            .overlay(Circle().stroke(Theme.paper.opacity(0.25)))
                            .frame(width: 26, height: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Choose the highlight colour in Notes")
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .noteMarkCard(radius: 10)
    }

    private func symbol(for id: String) -> String {
        switch id {
        case "bold": return "bold"
        case "italic": return "italic"
        case "underline": return "underline"
        case "strikethrough": return "strikethrough"
        default: return "link"
        }
    }

    private func button(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(GoldHoverStyle())
        .help(help)
    }
}

/// Gold text on hover and press, like the website's buttons.
private struct GoldHoverStyle: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(hovering || configuration.isPressed ? Theme.onSelection : Theme.paper)
            .background(RoundedRectangle(cornerRadius: 6).fill(configuration.isPressed ? Theme.selection : (hovering ? Theme.selection.opacity(0.85) : .clear)))
            .onHover { hovering = $0 }
    }
}
