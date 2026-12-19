import Foundation

/// User settings, stored in UserDefaults.
enum Prefs {
    private static let d = UserDefaults.standard

    private static func bool(_ key: String, default value: Bool) -> Bool {
        d.object(forKey: key) == nil ? value : d.bool(forKey: key)
    }

    static var enabled: Bool {
        get { bool("enabled", default: true) }
        set { d.set(newValue, forKey: "enabled"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var lineMarkers: Bool {
        get { bool("lineMarkers", default: true) }
        set { d.set(newValue, forKey: "lineMarkers") }
    }
    static var inlineStyles: Bool {
        get { bool("inlineStyles", default: true) }
        set { d.set(newValue, forKey: "inlineStyles") }
    }
    static var slashCommands: Bool {
        get { bool("slashCommands", default: true) }
        set { d.set(newValue, forKey: "slashCommands") }
    }
    static var formatBar: Bool {
        get { bool("formatBar", default: true) }
        set { d.set(newValue, forKey: "formatBar") }
    }
    static var searchShortcuts: Bool {
        get { bool("searchShortcuts", default: true) }
        set { d.set(newValue, forKey: "searchShortcuts") }
    }
    static var holdCommandCheatSheet: Bool {
        get { bool("holdCommandCheatSheet", default: true) }
        set { d.set(newValue, forKey: "holdCommandCheatSheet") }
    }
    static var emoji: Bool {
        get { bool("emoji", default: true) }
        set { d.set(newValue, forKey: "emoji") }
    }
    static var titledLinks: Bool {
        get { bool("titledLinks", default: true) }
        set { d.set(newValue, forKey: "titledLinks") }
    }
    static var reminders: Bool {
        get { bool("reminders", default: true) }
        set { d.set(newValue, forKey: "reminders") }
    }
    static var reminderList: String {
        get { d.string(forKey: "reminderList") ?? "" }
        set { d.set(newValue, forKey: "reminderList") }
    }
    static var recentNoteIDs: [String] {
        get { d.stringArray(forKey: "recentNoteIDs") ?? [] }
        set { d.set(Array(newValue.prefix(30)), forKey: "recentNoteIDs") }
    }
    /// Buttons shown on the format bar, in order.
    static let allFormatBarItems = ["bold", "italic", "underline", "strikethrough", "link", "highlight"]
    static var formatBarItems: [String] {
        get {
            guard var items = d.stringArray(forKey: "formatBarItems") else { return allFormatBarItems }
            // Older versions stored one item per colour; they're now a single highlight button.
            let colours = Set(HighlightColor.allCases.map { $0.rawValue.lowercased() })
            if items.contains(where: colours.contains) {
                items.removeAll(where: colours.contains)
                if !items.contains("highlight") { items.append("highlight") }
            }
            return items
        }
        set { d.set(newValue, forKey: "formatBarItems") }
    }
    /// The highlight colour Notes last applied, read back from the text (hex RGB).
    static var notesHighlightHex: String? {
        get { d.string(forKey: "notesHighlightHex") }
        set { d.set(newValue, forKey: "notesHighlightHex") }
    }
    /// Colour used for ==text==, a HighlightColor raw value.
    static var inlineHighlightColor: String {
        get { d.string(forKey: "inlineHighlightColor") ?? "Mint" }
        set { d.set(newValue, forKey: "inlineHighlightColor") }
    }
    static var templatesFolder: String {
        get { d.string(forKey: "templatesFolder") ?? "Templates" }
        set { d.set(newValue, forKey: "templatesFolder") }
    }
    /// nil until the user has been asked once.
    static var updateChecksAllowed: Bool? {
        get { d.object(forKey: "updateChecksAllowed") == nil ? nil : d.bool(forKey: "updateChecksAllowed") }
        set { d.set(newValue, forKey: "updateChecksAllowed") }
    }
    static var lastUpdateCheck: Date? {
        get { d.object(forKey: "lastUpdateCheck") as? Date }
        set { d.set(newValue, forKey: "lastUpdateCheck") }
    }
    static var didShowWelcome: Bool {
        get { d.bool(forKey: "didShowWelcome") }
        set { d.set(newValue, forKey: "didShowWelcome") }
    }
}

extension Notification.Name {
    static let prefsChanged = Notification.Name("NoteMarkPrefsChanged")
    static let healthChanged = Notification.Name("NoteMarkHealthChanged")
}
