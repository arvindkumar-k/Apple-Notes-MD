import Foundation

public enum SlashAction: Equatable, Sendable {
    case block(BlockFormat)
    case divider
    case insertDate
    case insertTime
    case linkNote
    case insertEmoji(String)
    /// Block quote starting with an emoji, like a Notion callout.
    case callout(String)
    case collapseAll
    case expandAll
    case emojiPicker
    case template(noteID: String)
    /// Puts ‼️ / ❗️ / ⬇️ at the start of the line (nil clears it).
    case priority(Priority?)
}

public struct SlashCommand: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let symbol: String
    public let keywords: [String]
    public let action: SlashAction

    public init(id: String, title: String, subtitle: String, symbol: String, keywords: [String] = [], action: SlashAction) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.keywords = keywords
        self.action = action
    }
}

public enum SlashCatalog {
    public static let builtIn: [SlashCommand] = [
        .init(id: "title", title: "Title", subtitle: "#", symbol: "textformat.size.larger", keywords: ["h1"], action: .block(.title)),
        .init(id: "heading", title: "Heading", subtitle: "##", symbol: "textformat.size", keywords: ["h2"], action: .block(.heading)),
        .init(id: "subheading", title: "Subheading", subtitle: "###", symbol: "textformat.size.smaller", keywords: ["h3"], action: .block(.subheading)),
        .init(id: "body", title: "Body", subtitle: "Plain text", symbol: "text.alignleft", keywords: ["text", "paragraph"], action: .block(.body)),
        .init(id: "checklist", title: "Checklist", subtitle: "[]", symbol: "checklist", keywords: ["todo", "task"], action: .block(.checklist)),
        .init(id: "bulleted", title: "Bulleted List", subtitle: "•", symbol: "list.bullet", keywords: ["ul"], action: .block(.bulletedList)),
        .init(id: "dashed", title: "Dashed List", subtitle: "-", symbol: "list.dash", action: .block(.dashedList)),
        .init(id: "numbered", title: "Numbered List", subtitle: "1.", symbol: "list.number", keywords: ["ol"], action: .block(.numberedList)),
        .init(id: "code", title: "Code Block", subtitle: "```", symbol: "chevron.left.forwardslash.chevron.right", keywords: ["monostyled", "mono"], action: .block(.monostyled)),
        .init(id: "quote", title: "Block Quote", subtitle: ">", symbol: "text.quote", action: .block(.blockQuote)),
        .init(id: "divider", title: "Divider", subtitle: "---", symbol: "minus", keywords: ["rule", "line", "hr"], action: .divider),
        .init(id: "table", title: "Table", subtitle: "Insert a table", symbol: "tablecells", action: .block(.table)),
        .init(id: "toggle", title: "Toggle Section", subtitle: "Collapsible", symbol: "chevron.right.square", keywords: ["collapse", "fold", "section"], action: .block(.heading)),
        .init(id: "collapseall", title: "Collapse All Sections", subtitle: "Fold", symbol: "rectangle.compress.vertical", keywords: ["toggle", "fold"], action: .collapseAll),
        .init(id: "expandall", title: "Expand All Sections", subtitle: "Unfold", symbol: "rectangle.expand.vertical", keywords: ["toggle", "unfold"], action: .expandAll),
        .init(id: "callout", title: "Callout", subtitle: "💡", symbol: "lightbulb", keywords: ["tip", "box"], action: .callout("💡")),
        .init(id: "callout-warning", title: "Warning Callout", subtitle: "⚠️", symbol: "exclamationmark.triangle", keywords: ["callout", "caution"], action: .callout("⚠️")),
        .init(id: "callout-info", title: "Info Callout", subtitle: "ℹ️", symbol: "info.circle", keywords: ["callout", "note"], action: .callout("ℹ️")),
        .init(id: "callout-success", title: "Success Callout", subtitle: "✅", symbol: "checkmark.seal", keywords: ["callout", "done"], action: .callout("✅")),
        .init(id: "emoji", title: "Emoji", subtitle: ":name", symbol: "face.smiling", keywords: ["emoji", "smiley"], action: .emojiPicker),
        .init(id: "link", title: "Link to Note", subtitle: ">>", symbol: "link", keywords: ["note", "backlink", "wiki"], action: .linkNote),
        .init(id: "priority-high", title: "High Priority", subtitle: "‼️  ⌃⌘1", symbol: "exclamationmark.2", keywords: ["important", "urgent", "priority"], action: .priority(.high)),
        .init(id: "priority-medium", title: "Medium Priority", subtitle: "❗️  ⌃⌘2", symbol: "exclamationmark", keywords: ["important", "priority"], action: .priority(.medium)),
        .init(id: "priority-low", title: "Low Priority", subtitle: "⬇️  ⌃⌘3", symbol: "arrow.down.circle", keywords: ["less", "important", "priority"], action: .priority(.low)),
        .init(id: "priority-clear", title: "Clear Priority", subtitle: "⌃⌘0", symbol: "xmark.circle", keywords: ["priority", "remove"], action: .priority(nil)),
        .init(id: "date", title: "Today's Date", subtitle: "Insert the date", symbol: "calendar", keywords: ["today"], action: .insertDate),
        .init(id: "time", title: "Current Time", subtitle: "Insert the time", symbol: "clock", keywords: ["now"], action: .insertTime),
    ]

    public static func emojiCommands(query: String) -> [SlashCommand] {
        EmojiCatalog.search(query).map {
            .init(id: "emoji:" + $0.name, title: $0.name.replacingOccurrences(of: "_", with: " "),
                  subtitle: ":\($0.name):", symbol: "", action: .insertEmoji($0.emoji))
        }
    }

    public static func templateCommand(noteID: String, name: String) -> SlashCommand {
        .init(id: "template:" + noteID, title: name, subtitle: "Template", symbol: "doc.on.doc", keywords: ["template"], action: .template(noteID: noteID))
    }

    /// Ranks commands for a query: word-prefix matches first, then substring matches.
    public static func filter(_ commands: [SlashCommand], query: String) -> [SlashCommand] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return commands }
        var prefix: [SlashCommand] = []
        var contains: [SlashCommand] = []
        for c in commands {
            let words = (c.title.lowercased().split(separator: " ").map(String.init)) + c.keywords.map { $0.lowercased() }
            if c.title.lowercased().hasPrefix(q) || words.contains(where: { $0.hasPrefix(q) }) {
                prefix.append(c)
            } else if c.title.lowercased().contains(q) || c.keywords.contains(where: { $0.lowercased().contains(q) }) {
                contains.append(c)
            }
        }
        return prefix + contains
    }
}
