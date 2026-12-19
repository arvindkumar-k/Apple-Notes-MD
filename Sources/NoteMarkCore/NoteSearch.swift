import Foundation

public struct NoteRecord: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let text: String
    /// Notes' own tags (`#work`). Notes stores these as inline attachments, so
    /// they are often missing from `text`; NoteMark fills them in separately.
    public var tags: [String]

    public init(id: String, title: String, text: String, tags: [String] = []) {
        self.id = id
        self.title = title
        self.text = text
        self.tags = tags
    }
}

public struct SearchSnippet: Equatable, Sendable, Hashable {
    /// The excerpt shown to the user.
    public let text: String
    /// Ranges of matched words inside `text` (UTF-16).
    public let matches: [NSRange]
}

public struct SearchHit: Equatable, Sendable, Identifiable {
    public var id: String { note.id }
    public let note: NoteRecord
    public let snippets: [SearchSnippet]
    public let score: Int
}

public enum NoteSearch {
    public static func words(in query: String) -> [String] {
        query.lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// Keeps notes that contain every word of the query (in the title or the body),
    /// and shows where each word appears.
    public static func search(_ notes: [NoteRecord], query: String, maxSnippets: Int = 3) -> [SearchHit] {
        let terms = words(in: query)
        guard !terms.isEmpty else { return [] }
        var hits: [SearchHit] = []
        for note in notes {
            let hay = (note.title + "\n" + note.text) as NSString
            var allFound = true
            var found: [NSRange] = []
            var tagHits = 0
            for t in terms {
                if isTag(t), hasTag(note, t) { tagHits += 1; continue }
                let r = hay.range(of: t, options: [.caseInsensitive, .diacriticInsensitive])
                if r.location == NSNotFound { allFound = false; break }
                found.append(r)
            }
            guard allFound else { continue }
            let titleHits = terms.filter { note.title.localizedCaseInsensitiveContains($0) }.count
            var snippets = makeSnippets(text: note.text as NSString, terms: terms, limit: maxSnippets)
            if snippets.isEmpty && tagHits > 0 {
                let line = note.tags.map { "#" + $0 }.joined(separator: " ")
                let ns = line as NSString
                let marks = terms.filter(isTag).map { ns.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) }
                    .filter { $0.location != NSNotFound }
                snippets = [SearchSnippet(text: line, matches: marks)]
            }
            hits.append(SearchHit(note: note, snippets: snippets, score: titleHits * 10 + tagHits * 5 + snippets.count))
        }
        return hits.sorted { $0.score == $1.score ? $0.note.title < $1.note.title : $0.score > $1.score }
    }

    static func isTag(_ term: String) -> Bool { term.count > 1 && term.hasPrefix("#") }

    /// `#wor` matches a note tagged `#work`, like typing in Notes' tag browser.
    static func hasTag(_ note: NoteRecord, _ term: String) -> Bool {
        let want = term.dropFirst().lowercased()
        return note.tags.contains { $0.lowercased().hasPrefix(want) }
    }

    static func makeSnippets(text: NSString, terms: [String], limit: Int, radius: Int = 40) -> [SearchSnippet] {
        var out: [SearchSnippet] = []
        var covered: [NSRange] = []
        for t in terms {
            var searchRange = NSRange(location: 0, length: text.length)
            while out.count < limit {
                let r = text.range(of: t, options: [.caseInsensitive, .diacriticInsensitive], range: searchRange)
                if r.location == NSNotFound { break }
                searchRange = NSRange(location: r.upperBound, length: text.length - r.upperBound)
                if covered.contains(where: { NSIntersectionRange($0, r).length > 0 }) { continue }
                let start = max(0, r.location - radius)
                let end = min(text.length, r.upperBound + radius)
                let window = text.rangeOfComposedCharacterSequences(for: NSRange(location: start, length: end - start))
                covered.append(window)
                var excerpt = text.substring(with: window)
                    .replacingOccurrences(of: "\n", with: " ")
                var offset = 0
                if window.location > 0 { excerpt = "…" + excerpt; offset = 1 }
                if window.upperBound < text.length { excerpt += "…" }
                // Mark every term inside this excerpt.
                let ex = excerpt as NSString
                var marks: [NSRange] = []
                for term in terms {
                    var sr = NSRange(location: offset, length: ex.length - offset)
                    while true {
                        let m = ex.range(of: term, options: [.caseInsensitive, .diacriticInsensitive], range: sr)
                        if m.location == NSNotFound { break }
                        marks.append(m)
                        sr = NSRange(location: m.upperBound, length: ex.length - m.upperBound)
                    }
                }
                out.append(SearchSnippet(text: excerpt, matches: marks.sorted { $0.location < $1.location }))
                break // one snippet per term keeps the list readable
            }
        }
        return out
    }
}

public enum Backlinks {
    /// Note links are stored inside the gzipped note data as
    /// `applenotes:note/<IDENTIFIER>`. Checking for the identifier is enough to
    /// know whether one note links to another.
    public static func data(_ data: Data, references identifier: String) -> Bool {
        guard !identifier.isEmpty else { return false }
        for variant in Set([identifier, identifier.uppercased(), identifier.lowercased()]) {
            if let needle = variant.data(using: .utf8), data.range(of: needle) != nil {
                return true
            }
        }
        return false
    }

    /// `x-coredata://<store>/ICNote/p123` → 123
    public static func primaryKey(fromNoteID id: String) -> Int? {
        guard let last = id.split(separator: "/").last, last.hasPrefix("p") else { return nil }
        return Int(last.dropFirst())
    }

    /// `x-coredata://<store>/ICNote/p123`, 456 → `x-coredata://<store>/ICNote/p456`
    public static func noteID(sibling id: String, primaryKey: Int) -> String? {
        guard let slash = id.range(of: "/", options: .backwards) else { return nil }
        return String(id[..<slash.upperBound]) + "p\(primaryKey)"
    }
}
