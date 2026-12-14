import AppKit
import SwiftUI

@MainActor
final class FormatBarModel: ObservableObject {
    @Published var editingLink = false
    @Published var url = ""
    var perform: ((FormatBarAction) -> Void)?
    var submitLink: ((String) -> Void)?
    var cancelLink: (() -> Void)?
}

enum FormatBarAction {
    case bold, italic, underline, strikethrough, link
    case highlight(HighlightColor)
}

/// Floating bar shown above selected text in a note.
@MainActor
final class FormatBar {
    static let shared = FormatBar()

    private let model = FormatBarModel()
    private lazy var panel: FloatingPanel = {
        let p = FloatingPanel(rect: NSRect(x: 0, y: 0, width: 360, height: 40), allowsKey: true)
        p.contentView = ClickThroughHostingView(rootView: FormatBarView(model: model))
        return p
    }()
    private var selection = NSRange(location: 0, length: 0)
    private var element: AXUIElement?

    var isVisible: Bool { panel.isVisible }
    var isEditingLink: Bool { model.editingLink }

    func contains(_ p: NSPoint) -> Bool { panel.isVisible && panel.frame.insetBy(dx: -4, dy: -4).contains(p) }

    func show(above rect: NSRect, selection: NSRange, element: AXUIElement) {
        self.selection = selection
        self.element = element
        model.editingLink = false
        model.url = ""
        model.perform = { [weak self] in self?.perform($0) }
        model.submitLink = { [weak self] in self?.finishLink($0) }
        model.cancelLink = { [weak self] in self?.hide(); NotesBridge.shared.notesApp?.activate() }
        let size = NSSize(width: 360, height: 40)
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
        case .highlight(let color):
            if !bridge.press(.highlightColor(color)) && !bridge.press(.highlight) {
                HealthMonitor.shared.reportFailure("Highlight (needs macOS 15 or later)")
            }
        case .link:
            model.url = (NSPasteboard.general.string(forType: .string)).flatMap { s in
                s.hasPrefix("http://") || s.hasPrefix("https://") || s.hasPrefix("mailto:") ? s : nil
            } ?? ""
            model.editingLink = true
            panel.makeKeyAndOrderFront(nil)
        }
    }

    private func finishLink(_ url: String) {
        let trimmed = url.trimmingCharacters(in: .whitespaces)
        guard let element, !trimmed.isEmpty else { hide(); return }
        let range = selection
        hide()
        NotesBridge.shared.notesApp?.activate()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            await NotesBridge.shared.addLink(url: trimmed, range: range, in: element)
        }
    }
}

struct FormatBarView: View {
    @ObservedObject var model: FormatBarModel
    @FocusState private var urlFocused: Bool

    var body: some View {
        HStack(spacing: 2) {
            if model.editingLink {
                Image(systemName: "link").foregroundStyle(.secondary).padding(.leading, 8)
                TextField("https://", text: $model.url)
                    .textFieldStyle(.plain)
                    .focused($urlFocused)
                    .onSubmit { model.submitLink?(model.url) }
                    .onExitCommand { model.cancelLink?() }
                    .onAppear { urlFocused = true }
                button("checkmark", help: "Add Link") { model.submitLink?(model.url) }
            } else {
                button("bold", help: "Bold") { model.perform?(.bold) }
                button("italic", help: "Italic") { model.perform?(.italic) }
                button("underline", help: "Underline") { model.perform?(.underline) }
                button("strikethrough", help: "Strikethrough") { model.perform?(.strikethrough) }
                button("link", help: "Link") { model.perform?(.link) }
                Divider().frame(height: 20).padding(.horizontal, 4)
                ForEach(HighlightColor.allCases, id: \.self) { color in
                    Button { model.perform?(.highlight(color)) } label: {
                        Circle().fill(Color(nsColor: color.swatch)).frame(width: 16, height: 16)
                            .overlay(Circle().stroke(Color.primary.opacity(0.2)))
                            .frame(width: 26, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Highlight \(color.rawValue)")
                }
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 40)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.1)))
    }

    private func button(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
