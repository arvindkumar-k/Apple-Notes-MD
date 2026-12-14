import Foundation

/// A paragraph format that Apple Notes offers in its Format menu.
public enum BlockFormat: String, CaseIterable, Sendable {
    case title, heading, subheading, body
    case checklist, monostyled, blockQuote
    case bulletedList, dashedList, numberedList
    case table
}

/// What to do after the user typed a line marker followed by Space.
public enum LineMarkerAction: Equatable, Sendable {
    case block(BlockFormat, checked: Bool)
    case divider
}

public struct LineMarkerMatch: Equatable, Sendable {
    public let action: LineMarkerAction
    /// UTF-16 length of the marker, including the trailing space.
    public let length: Int
}

public enum InlineStyle: String, Sendable {
    case bold, italic, strikethrough, highlight
}

public enum InlineKind: Equatable, Sendable {
    case style(InlineStyle)
    case link(url: String)
}

public struct InlineMatch: Equatable, Sendable {
    public let kind: InlineKind
    /// Range of the full Markdown expression inside the analysed prefix (UTF-16).
    public let range: NSRange
    /// The visible text that replaces the expression.
    public let text: String
}

public enum MarkdownRules {
    /// Characters that can complete an inline expression or a marker.
    public static let triggerCharacters: Set<Character> = [" ", "*", "~", "=", ")", "/", ":"]

    /// The text drawn for `---`. Notes has no native rule, so a row of
    /// box-drawing characters stands in for it.
    public static let dividerText = String(repeating: "\u{2500}", count: 24)

    static let lineMarkers: [(String, LineMarkerAction)] = [
        ("#", .block(.title, checked: false)),
        ("##", .block(.heading, checked: false)),
        ("###", .block(.subheading, checked: false)),
        ("[]", .block(.checklist, checked: false)),
        ("[ ]", .block(.checklist, checked: false)),
        ("[x]", .block(.checklist, checked: true)),
        ("[X]", .block(.checklist, checked: true)),
        ("```", .block(.monostyled, checked: false)),
        (">", .block(.blockQuote, checked: false)),
        ("---", .divider),
        ("***", .divider),
    ]

    /// The Korean input source types ₩ on the backtick key, so `₩₩₩` means a code block.
    public static func normalizeKorean(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{20A9}", with: "`")
            .replacingOccurrences(of: "\u{FFE6}", with: "`") // full-width won sign
    }

    /// - Parameter prefix: text from the start of the paragraph up to the caret,
    ///   after the Space was inserted.
    public static func lineMarker(forPrefix prefix: String) -> LineMarkerMatch? {
        guard prefix.hasSuffix(" ") else { return nil }
        let marker = String(normalizeKorean(prefix).dropLast())
        guard let hit = lineMarkers.first(where: { $0.0 == marker }) else { return nil }
        return LineMarkerMatch(action: hit.1, length: (prefix as NSString).length)
    }

    // MARK: Inline

    private struct InlinePattern {
        let regex: NSRegularExpression
        let make: ([String]) -> InlineKind
    }

    private static func re(_ p: String) -> NSRegularExpression {
        // Patterns are constants; a failure here is a programming error.
        try! NSRegularExpression(pattern: p, options: [])
    }

    private static let inlinePatterns: [InlinePattern] = [
        InlinePattern(regex: re(#"\[([^\]\n]+)\]\(([^)\s]+)\)$"#), make: { .link(url: $0[1]) }),
        InlinePattern(regex: re(#"\*\*(?=\S)([^*\n]+?)(?<=\S)\*\*$"#), make: { _ in .style(.bold) }),
        InlinePattern(regex: re(#"~~(?=\S)([^~\n]+?)(?<=\S)~~$"#), make: { _ in .style(.strikethrough) }),
        InlinePattern(regex: re(#"==(?=\S)([^=\n]+?)(?<=\S)==$"#), make: { _ in .style(.highlight) }),
        InlinePattern(regex: re(#"(?<![*\w])\*(?=[^\s*])([^*\n]+?)(?<=[^\s*])\*$"#), make: { _ in .style(.italic) }),
    ]

    /// Finds an inline Markdown expression that ends exactly at the end of `prefix`.
    public static func inlineMatch(forPrefix prefix: String) -> InlineMatch? {
        let ns = prefix as NSString
        let whole = NSRange(location: 0, length: ns.length)
        for p in inlinePatterns {
            guard let m = p.regex.firstMatch(in: prefix, options: [], range: whole) else { continue }
            var groups: [String] = []
            for i in 1..<m.numberOfRanges {
                let r = m.range(at: i)
                groups.append(r.location == NSNotFound ? "" : ns.substring(with: r))
            }
            return InlineMatch(kind: p.make(groups), range: m.range, text: groups.first ?? "")
        }
        return nil
    }

    // MARK: Paragraph helpers

    /// Returns the range of the paragraph holding `caret` and the text before the caret.
    public static func paragraphPrefix(in text: NSString, caret: Int) -> (paragraph: NSRange, prefix: String)? {
        guard caret >= 0, caret <= text.length else { return nil }
        let para = text.paragraphRange(for: NSRange(location: caret, length: 0))
        let start = para.location
        guard caret >= start else { return nil }
        let prefix = text.substring(with: NSRange(location: start, length: caret - start))
        return (para, prefix)
    }

    // MARK: Templates

    public static func expandTemplate(_ s: String, date: Date = Date(), locale: Locale = .current) -> String {
        let d = DateFormatter()
        d.locale = locale
        d.dateStyle = .long
        d.timeStyle = .none
        let t = DateFormatter()
        t.locale = locale
        t.dateStyle = .none
        t.timeStyle = .short
        return s.replacingOccurrences(of: "{{date}}", with: d.string(from: date))
            .replacingOccurrences(of: "{{time}}", with: t.string(from: date))
    }
}
