import AppKit
import Combine
import SwiftUI
import ServiceManagement

@MainActor
final class SettingsModel: ObservableObject {
    @Published var enabled = Prefs.enabled { didSet { Prefs.enabled = enabled } }
    @Published var lineMarkers = Prefs.lineMarkers { didSet { Prefs.lineMarkers = lineMarkers } }
    @Published var inlineStyles = Prefs.inlineStyles { didSet { Prefs.inlineStyles = inlineStyles } }
    @Published var slashCommands = Prefs.slashCommands { didSet { Prefs.slashCommands = slashCommands } }
    @Published var formatBar = Prefs.formatBar { didSet { Prefs.formatBar = formatBar } }
    @Published var searchShortcuts = Prefs.searchShortcuts { didSet { Prefs.searchShortcuts = searchShortcuts } }
    @Published var holdCommandCheatSheet = Prefs.holdCommandCheatSheet { didSet { Prefs.holdCommandCheatSheet = holdCommandCheatSheet } }
    @Published var templatesFolder = Prefs.templatesFolder { didSet { Prefs.templatesFolder = templatesFolder } }
    @Published var emoji = Prefs.emoji { didSet { Prefs.emoji = emoji } }
    @Published var titledLinks = Prefs.titledLinks { didSet { Prefs.titledLinks = titledLinks } }
    @Published var reminders = Prefs.reminders { didSet { Prefs.reminders = reminders } }
    @Published var reminderList = Prefs.reminderList { didSet { Prefs.reminderList = reminderList } }
    @Published var updateChecks = Prefs.updateChecksAllowed ?? false { didSet { Prefs.updateChecksAllowed = updateChecks } }
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled {
        didSet {
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSSound.beep()
            }
        }
    }
    @Published var formatBarItems = Set(Prefs.formatBarItems) {
        didSet { Prefs.formatBarItems = Prefs.allFormatBarItems.filter { formatBarItems.contains($0) } }
    }
    @Published var inlineHighlight = Prefs.inlineHighlightColor { didSet { Prefs.inlineHighlightColor = inlineHighlight } }
    @Published var accessibility = Permissions.accessibility
    @Published var fullDisk = Permissions.fullDiskAccess

    func refreshPermissions() {
        accessibility = Permissions.accessibility
        fullDisk = Permissions.fullDiskAccess
        enabled = Prefs.enabled
    }
}

enum SettingsTab: Hashable { case general, permissions, cheatSheet }

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @State var tab: SettingsTab
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $tab) {
            general.tabItem { Label("General", systemImage: "gearshape") }.tag(SettingsTab.general)
            permissions.tabItem { Label("Permissions", systemImage: "lock.shield") }.tag(SettingsTab.permissions)
            CheatSheet().tabItem { Label("Cheat Sheet", systemImage: "text.book.closed") }.tag(SettingsTab.cheatSheet)
        }
        .frame(width: 560, height: 520)
        .padding()
        .onReceive(timer) { _ in model.refreshPermissions() }
    }

    private var general: some View {
        Form {
            Section {
                Toggle("Enable NoteMark", isOn: $model.enabled)
                Toggle("Launch at login", isOn: $model.launchAtLogin)
            }
            Section("Features") {
                Toggle("Line markers (# Title, [] checklist, ``` code, > quote, --- divider)", isOn: $model.lineMarkers)
                Toggle("Inline styles (**bold**, *italic*, ~~strike~~, ==highlight==, links)", isOn: $model.inlineStyles)
                Toggle("Slash commands ( / )", isOn: $model.slashCommands)
                Toggle("Format bar on selected text", isOn: $model.formatBar)
                Toggle("⌘S search, ⌘R backlinks, ⌘J jump and ⌃⌘1–3 priority inside Notes", isOn: $model.searchShortcuts)
                Toggle("Hold ⌘ in Notes to show the cheat sheet", isOn: $model.holdCommandCheatSheet)
                Toggle("Emoji (:name and :name:)", isOn: $model.emoji)
                Toggle("Pasted URLs become links with the page title", isOn: $model.titledLinks)
            }
            Section("Reminders") {
                Toggle("Lines ending in @date add an Apple Reminder", isOn: $model.reminders)
                TextField("Reminders list (blank = default)", text: $model.reminderList)
                Text("Example: “Call bank @tomorrow 3pm”, then Return.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Format bar") {
                Text("Choose what appears when you select text.").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 14) {
                    ForEach(["bold", "italic", "underline", "strikethrough", "link"], id: \.self) { id in
                        Toggle(isOn: binding(id)) {
                            Image(systemName: id == "link" ? "link" : id).help(id.capitalized)
                        }
                        .toggleStyle(.button)
                    }
                }
                Toggle("Highlight button (Notes' current colour) and colour wheel", isOn: binding("highlight"))
            }
            Section("==Highlight==") {
                Picker("Colour for ==text==", selection: $model.inlineHighlight) {
                    ForEach(HighlightColor.allCases, id: \.self) { c in Text(c.rawValue).tag(c.rawValue) }
                }
            }
            Section("Templates") {
                TextField("Templates folder in Notes", text: $model.templatesFolder)
                Text("Every note in this folder appears in the / menu. {{date}} and {{time}} are filled in when you insert one.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Updates") {
                Toggle("Check for updates automatically", isOn: $model.updateChecks)
                Button("Check Now") { Task { await Updater.shared.check(userInitiated: true) } }
            }
            Section("Contact") {
                HStack {
                    Text("Questions, bugs or ideas? Email \(Support.email)")
                    Spacer()
                    Button("Contact Developer…") { Support.contact() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func binding(_ id: String) -> Binding<Bool> {
        Binding(get: { model.formatBarItems.contains(id) },
                set: { on in if on { model.formatBarItems.insert(id) } else { model.formatBarItems.remove(id) } })
    }

    private var permissions: some View {
        Form {
            Section {
                PermissionRow(title: "Accessibility", granted: model.accessibility,
                              detail: "Required. Lets NoteMark read the marker you type and press Notes' own Format menu items. On macOS 27 and later this is under System & App Protection Override: choose Choose Apps and add Notes only. Restart NoteMark after granting it.",
                              action: { AX.requestTrust(); Permissions.openAccessibilitySettings() })
                PermissionRow(title: "Automation › Notes", granted: nil,
                              detail: "Asked the first time you search or use templates. Lets NoteMark list your notes and open them.",
                              action: Permissions.openAutomationSettings)
                PermissionRow(title: "Full Disk Access", granted: model.fullDisk,
                              detail: "Optional, for backlinks (⌘R) and searching Notes' own #tags. NoteMark opens Notes' database read-only. Everything else works without it.",
                              action: Permissions.openFullDiskAccessSettings)
            }
            Section {
                Text("NoteMark has no analytics. Your notes are never copied anywhere or sent to a server, and removing NoteMark leaves them unchanged.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PermissionRow: View {
    let title: String
    let granted: Bool?
    let detail: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: granted == true ? "checkmark.circle.fill" : granted == false ? "exclamationmark.circle.fill" : "questionmark.circle")
                .foregroundStyle(granted == true ? .green : granted == false ? .orange : .secondary)
                .font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(granted == true ? "Open Settings" : "Grant…", action: action)
        }
        .padding(.vertical, 4)
    }
}

struct CheatSheet: View {
    static let rows: [(String, String)] = [
        ("# + Space", "Title"),
        ("## + Space", "Heading"),
        ("### + Space", "Subheading"),
        ("[] + Space", "Checklist"),
        ("[x] + Space", "Checked item"),
        ("``` + Space", "Code block (Return on an empty line leaves it)"),
        ("₩₩₩ + Space", "Code block with the Korean input source"),
        ("> + Space", "Block quote"),
        ("--- + Space", "Divider"),
        ("**bold**", "Bold"),
        ("*italic*", "Italic"),
        ("~~strike~~", "Strikethrough"),
        ("==highlight==", "Highlight"),
        ("[name](url)", "Link"),
        ("/", "Slash commands, callouts, toggles and templates"),
        (":fire", "Emoji picker (↑↓ and Return)"),
        (":tada:", "Emoji, converted right away"),
        (">>", "Link to another note"),
        ("Paste a URL", "Link titled with the page name"),
        ("task @tomorrow 3pm ↩", "Apple Reminder"),
        ("⌘J in Notes", "Jump by name: recent notes, folders, #tags, commands"),
        ("⌘S in Notes", "Search inside every note (#tag works too); last row creates a note"),
        ("⌥⌘M anywhere", "Same search from any app"),
        ("⌘R in Notes", "Backlinks to the open note"),
        ("esc", "Close the panel and go back to the note"),
        ("⌃⌘1 / 2 / 3", "Mark the line ‼️ high / ❗️ medium / ⬇️ low (again to remove)"),
        ("⌃⌘0", "Clear the line's priority marker"),
        ("Hold ⌘", "Show this cheat sheet over Notes"),
        ("Select text", "Format bar: bold, italic, underline, strikethrough, link, highlight colors"),
    ]

    var body: some View {
        ScrollView {
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
                ForEach(Self.rows.indices, id: \.self) { i in
                    GridRow {
                        Text(Self.rows[i].0).font(.system(.body, design: .monospaced))
                        Text(Self.rows[i].1).foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
        }
    }
}
