import XCTest
@testable import NoteMarkCore

final class MarkdownRulesTests: XCTestCase {
    func testHeadingMarkers() {
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "# ")?.action, .block(.title, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "## ")?.action, .block(.heading, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "### ")?.action, .block(.subheading, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "### ")?.length, 4)
        XCTAssertNil(MarkdownRules.lineMarker(forPrefix: "#### "))
        XCTAssertNil(MarkdownRules.lineMarker(forPrefix: "#"))
        XCTAssertNil(MarkdownRules.lineMarker(forPrefix: "text # "))
    }

    func testChecklistQuoteCodeDivider() {
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "[] ")?.action, .block(.checklist, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "[x] ")?.action, .block(.checklist, checked: true))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "``` ")?.action, .block(.monostyled, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "> ")?.action, .block(.blockQuote, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "--- ")?.action, .divider)
    }

    func testKoreanBackticks() {
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "₩₩₩ ")?.action, .block(.monostyled, checked: false))
        XCTAssertEqual(MarkdownRules.lineMarker(forPrefix: "₩₩₩ ")?.length, 4)
    }

    func testBold() {
        let m = MarkdownRules.inlineMatch(forPrefix: "hello **world**")
        XCTAssertEqual(m?.kind, .style(.bold))
        XCTAssertEqual(m?.text, "world")
        XCTAssertEqual(m?.range, NSRange(location: 6, length: 9))
    }

    func testBoldNotItalicWhileTyping() {
        XCTAssertNil(MarkdownRules.inlineMatch(forPrefix: "**world*"))
    }

    func testItalic() {
        let m = MarkdownRules.inlineMatch(forPrefix: "an *idea*")
        XCTAssertEqual(m?.kind, .style(.italic))
        XCTAssertEqual(m?.text, "idea")
        XCTAssertNil(MarkdownRules.inlineMatch(forPrefix: "2*3*"))
        XCTAssertNil(MarkdownRules.inlineMatch(forPrefix: "* item *"))
    }

    func testStrikeAndHighlight() {
        XCTAssertEqual(MarkdownRules.inlineMatch(forPrefix: "~~old~~")?.kind, .style(.strikethrough))
        XCTAssertEqual(MarkdownRules.inlineMatch(forPrefix: "a ==key point==")?.kind, .style(.highlight))
        XCTAssertEqual(MarkdownRules.inlineMatch(forPrefix: "a ==key point==")?.text, "key point")
        XCTAssertNil(MarkdownRules.inlineMatch(forPrefix: "a == b =="))
    }

    func testLink() {
        let m = MarkdownRules.inlineMatch(forPrefix: "see [Apple](https://apple.com)")
        XCTAssertEqual(m?.kind, .link(url: "https://apple.com"))
        XCTAssertEqual(m?.text, "Apple")
        XCTAssertEqual(m?.range.location, 4)
    }

    func testOnlyLastExpression() {
        let m = MarkdownRules.inlineMatch(forPrefix: "**a** and **b**")
        XCTAssertEqual(m?.text, "b")
        XCTAssertEqual(m?.range.location, 10)
    }

    func testParagraphPrefix() {
        let text = "first\n## sec" as NSString
        let r = MarkdownRules.paragraphPrefix(in: text, caret: text.length)
        XCTAssertEqual(r?.prefix, "## sec")
        XCTAssertEqual(r?.paragraph.location, 6)
    }

    func testTemplate() {
        let s = MarkdownRules.expandTemplate("Log {{date}}", date: Date(timeIntervalSince1970: 0), locale: Locale(identifier: "en_US"))
        XCTAssertTrue(s.hasPrefix("Log "))
        XCTAssertFalse(s.contains("{{date}}"))
    }

    func testSlashFilter() {
        let r = SlashCatalog.filter(SlashCatalog.builtIn, query: "head")
        XCTAssertEqual(r.first?.id, "heading")
        XCTAssertTrue(SlashCatalog.filter(SlashCatalog.builtIn, query: "todo").contains { $0.id == "checklist" })
        XCTAssertEqual(SlashCatalog.filter(SlashCatalog.builtIn, query: "").count, SlashCatalog.builtIn.count)
    }

    func testSearchRequiresEveryWord() {
        let notes = [
            NoteRecord(id: "1", title: "Groceries", text: "milk eggs bread"),
            NoteRecord(id: "2", title: "Trip", text: "pack bread and passport"),
        ]
        XCTAssertEqual(NoteSearch.search(notes, query: "bread").count, 2)
        let hits = NoteSearch.search(notes, query: "bread passport")
        XCTAssertEqual(hits.map(\.note.id), ["2"])
        // The note is shorter than one excerpt, so both words share a single snippet.
        XCTAssertEqual(hits.first?.snippets.count, 1)
        XCTAssertEqual(hits.first?.snippets.first?.matches.count, 2)
    }

    func testBacklinkHelpers() {
        let data = Data("xx applenotes:note/ABC-123?owner=1 yy".utf8)
        XCTAssertTrue(Backlinks.data(data, references: "abc-123"))
        XCTAssertFalse(Backlinks.data(data, references: "zzz"))
        XCTAssertEqual(Backlinks.primaryKey(fromNoteID: "x-coredata://S/ICNote/p42"), 42)
        XCTAssertEqual(Backlinks.noteID(sibling: "x-coredata://S/ICNote/p42", primaryKey: 7), "x-coredata://S/ICNote/p7")
    }
}
