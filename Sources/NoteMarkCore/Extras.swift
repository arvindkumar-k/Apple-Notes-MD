import Foundation

// MARK: Emoji

public struct EmojiEntry: Equatable, Sendable {
    public let emoji: String
    /// Lowercase shortcode, e.g. "grinning_face".
    public let name: String
}

public enum EmojiCatalog {
    /// Friendly short names people type, mapped to emoji.
    static let aliases: [String: String] = [
        "+1": "👍", "thumbsup": "👍", "-1": "👎", "thumbsdown": "👎", "heart": "❤️", "fire": "🔥",
        "tada": "🎉", "party": "🎉", "check": "✅", "done": "✅", "x": "❌", "warning": "⚠️", "bulb": "💡",
        "idea": "💡", "star": "⭐", "rocket": "🚀", "eyes": "👀", "pin": "📌", "memo": "📝", "note": "📝",
        "smile": "😄", "laugh": "😂", "joy": "😂", "wink": "😉", "cry": "😢", "think": "🤔", "thinking": "🤔",
        "clap": "👏", "pray": "🙏", "ok": "👌", "wave": "👋", "100": "💯", "calendar": "📅", "clock": "⏰",
        "question": "❓", "info": "ℹ️", "book": "📖", "link": "🔗", "lock": "🔒", "key": "🔑", "money": "💰",
        "coffee": "☕", "sparkles": "✨", "zap": "⚡", "bug": "🐛", "construction": "🚧", "red": "🔴",
        "green": "🟢", "yellow": "🟡", "blue": "🔵", "sun": "☀️", "moon": "🌙", "home": "🏠", "mail": "✉️",
    ]

    /// Every emoji in Unicode with its official name, plus the aliases above. Built once.
    public static let all: [EmojiEntry] = {
        var out: [EmojiEntry] = aliases.sorted { $0.key < $1.key }.map { EmojiEntry(emoji: $0.value, name: $0.key) }
        var seen = Set(out.map(\.name))
        let ranges: [ClosedRange<UInt32>] = [0x1F300...0x1F5FF, 0x1F600...0x1F64F, 0x1F680...0x1F6FF,
                                             0x1F900...0x1F9FF, 0x1FA70...0x1FAFF, 0x2600...0x27BF]
        for range in ranges {
            for v in range {
                guard let scalar = Unicode.Scalar(v), scalar.properties.isEmojiPresentation,
                      let raw = scalar.properties.name else { continue }
                let name = raw.lowercased().replacingOccurrences(of: " ", with: "_").replacingOccurrences(of: "-", with: "_")
                guard !seen.contains(name) else { continue }
                seen.insert(name)
                out.append(EmojiEntry(emoji: String(scalar), name: name))
            }
        }
        return out
    }()

    public static func exact(_ name: String) -> EmojiEntry? {
        let n = name.lowercased()
        return all.first { $0.name == n }
    }

    /// Prefix matches on the whole name first, then on any word of it.
    public static func search(_ query: String, limit: Int = 40) -> [EmojiEntry] {
        let q = query.lowercased()
        guard !q.isEmpty else { return [] }
        var first: [EmojiEntry] = []
        var second: [EmojiEntry] = []
        for e in all {
            if e.name.hasPrefix(q) { first.append(e) }
            else if e.name.split(separator: "_").contains(where: { $0.hasPrefix(q) }) { second.append(e) }
            if first.count >= limit { break }
        }
        return Array((first + second).prefix(limit))
    }

    private static let typingRegex = try! NSRegularExpression(pattern: #"(?:^|\s):([a-z0-9_+\-]{2,})$"#, options: [.caseInsensitive])
    private static let closedRegex = try! NSRegularExpression(pattern: #"(?:^|\s)(:([a-z0-9_+\-]+):)$"#, options: [.caseInsensitive])

    /// `"hi :fir"` → (location of ":", "fir")
    public static func typingQuery(inPrefix prefix: String) -> (colon: Int, query: String)? {
        let ns = prefix as NSString
        guard let m = typingRegex.firstMatch(in: prefix, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let q = m.range(at: 1)
        return (q.location - 1, ns.substring(with: q))
    }

    /// `"hi :fire:"` → (range of ":fire:", "🔥")
    public static func closedShortcode(inPrefix prefix: String) -> (range: NSRange, emoji: String)? {
        let ns = prefix as NSString
        guard let m = closedRegex.firstMatch(in: prefix, range: NSRange(location: 0, length: ns.length)),
              let e = exact(ns.substring(with: m.range(at: 2))) else { return nil }
        return (m.range(at: 1), e.emoji)
    }
}

// MARK: Links

public enum LinkTools {
    private static let urlRegex = try! NSRegularExpression(pattern: #"^https?://[^\s<>"]+$"#, options: [.caseInsensitive])

    public static func isBareURL(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return urlRegex.firstMatch(in: t, range: NSRange(location: 0, length: (t as NSString).length)) != nil
    }

    /// Pulls a page title from HTML: og:title, then <title>.
    public static func title(fromHTML html: String) -> String? {
        let patterns = [
            #"<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']"#,
            #"<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:title["']"#,
            #"<title[^>]*>([^<]+)</title>"#,
        ]
        let ns = html as NSString
        for p in patterns {
            guard let re = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]),
                  let m = re.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)) else { continue }
            let t = decodeEntities(ns.substring(with: m.range(at: 1)))
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { return t }
        }
        return nil
    }

    static func decodeEntities(_ s: String) -> String {
        var out = s
        for (k, v) in ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&#x27;": "'", "&nbsp;": " ", "&ndash;": "–", "&mdash;": "—"] {
            out = out.replacingOccurrences(of: k, with: v)
        }
        return out
    }

    /// Escapes characters that would break a Markdown link label.
    public static func markdownLink(title: String, url: String) -> String {
        let label = title.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
        return "[\(label)](\(url))"
    }
}

// MARK: Reminders

public struct ReminderRequest: Equatable, Sendable {
    /// The task text without the @date part.
    public let title: String
    /// What followed the @, e.g. "tomorrow 3pm".
    public let when: String
    /// Range of " @…" inside the paragraph text.
    public let tokenRange: NSRange
}

public enum ReminderParser {
    private static let regex = try! NSRegularExpression(pattern: #"\s@([^@\n]{2,40})$"#, options: [])

    /// `"Call bank @tomorrow 3pm"` → title "Call bank", when "tomorrow 3pm".
    public static func parse(_ paragraph: String) -> ReminderRequest? {
        let text = paragraph.trimmingCharacters(in: .newlines)
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let title = ns.substring(to: m.range.location).trimmingCharacters(in: .whitespaces)
        let when = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty, !when.isEmpty else { return nil }
        return ReminderRequest(title: title, when: when, tokenRange: m.range)
    }
}

// MARK: Jump palette

public enum Palette {
    private static let tagRegex = try! NSRegularExpression(pattern: #"(?:^|\s)#([\p{L}][\p{L}\p{N}_\-/]*)"#, options: [])

    /// Tags used across notes, most used first.
    public static func tags(in notes: [NoteRecord]) -> [(tag: String, count: Int)] {
        var counts: [String: Int] = [:]
        for n in notes {
            let ns = n.text as NSString
            var seen = Set<String>()
            for m in tagRegex.matches(in: n.text, range: NSRange(location: 0, length: ns.length)) {
                let t = ns.substring(with: m.range(at: 1)).lowercased()
                if seen.insert(t).inserted { counts[t, default: 0] += 1 }
            }
        }
        return counts.map { ($0.key, $0.value) }.sorted { $0.count == $1.count ? $0.tag < $1.tag : $0.count > $1.count }
    }

    /// 0 = no match, higher is better: whole-title prefix, word prefix, then substring.
    public static func score(_ title: String, query: String) -> Int {
        let t = title.lowercased()
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return 1 }
        if t.hasPrefix(q) { return 3 }
        if t.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains(where: { $0.hasPrefix(q) }) { return 2 }
        return t.contains(q) ? 1 : 0
    }
}
