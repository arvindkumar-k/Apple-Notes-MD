import XCTest
@testable import NoteMarkCore
#if canImport(AppKit)
import AppKit
#endif

final class ExtrasTests: XCTestCase {
    func testEmojiCatalog() {
        XCTAssertEqual(EmojiCatalog.exact("fire")?.emoji, "🔥")
        XCTAssertEqual(EmojiCatalog.exact("grinning_face")?.emoji, "😀")
        XCTAssertTrue(EmojiCatalog.search("fir").contains { $0.emoji == "🔥" })
        XCTAssertTrue(EmojiCatalog.search("rocket").first?.emoji == "🚀")
    }

    func testEmojiTyping() {
        XCTAssertEqual(EmojiCatalog.typingQuery(inPrefix: "hi :fi")?.query, "fi")
        XCTAssertEqual(EmojiCatalog.typingQuery(inPrefix: "hi :fi")?.colon, 3)
        XCTAssertNil(EmojiCatalog.typingQuery(inPrefix: "time 10:30"))
        XCTAssertNil(EmojiCatalog.typingQuery(inPrefix: "hi :f"))
        let c = EmojiCatalog.closedShortcode(inPrefix: "nice :tada:")
        XCTAssertEqual(c?.emoji, "🎉")
        XCTAssertEqual(c?.range, NSRange(location: 5, length: 6))
        XCTAssertNil(EmojiCatalog.closedShortcode(inPrefix: "a :notanemoji:"))
    }

    func testLinks() {
        XCTAssertTrue(LinkTools.isBareURL("https://apple.com/mac"))
        XCTAssertFalse(LinkTools.isBareURL("see https://apple.com"))
        XCTAssertEqual(LinkTools.title(fromHTML: "<html><head><title> Mac - Apple &amp; co</title></head>"), "Mac - Apple & co")
        XCTAssertEqual(LinkTools.title(fromHTML: #"<meta property="og:title" content="Hello"><title>x</title>"#), "Hello")
        XCTAssertEqual(LinkTools.markdownLink(title: "A [b]", url: "https://x.y"), "[A (b)](https://x.y)")
    }

    func testReminder() {
        let r = ReminderParser.parse("Call bank @tomorrow 3pm\n")
        XCTAssertEqual(r?.title, "Call bank")
        XCTAssertEqual(r?.when, "tomorrow 3pm")
        XCTAssertEqual(r?.tokenRange.location, 9)
        XCTAssertNil(ReminderParser.parse("mail me at a@b.com"))
        XCTAssertNil(ReminderParser.parse("@tomorrow"))
    }
}

final class PaletteTests: XCTestCase {
    func testTags() {
        let notes = [NoteRecord(id: "1", title: "a", text: "#work stuff #home"), NoteRecord(id: "2", title: "b", text: "x #work and a#notatag")]
        let t = Palette.tags(in: notes)
        XCTAssertEqual(t.first?.tag, "work")
        XCTAssertEqual(t.first?.count, 2)
        XCTAssertFalse(t.contains { $0.tag == "notatag" })
    }

    func testScore() {
        XCTAssertEqual(Palette.score("Grocery list", query: "gro"), 3)
        XCTAssertEqual(Palette.score("My grocery list", query: "gro"), 2)
        XCTAssertEqual(Palette.score("Hiking", query: "kin"), 1)
        XCTAssertEqual(Palette.score("Hiking", query: "zzz"), 0)
    }

    func testTagSearch() {
        let notes = [
            NoteRecord(id: "1", title: "Shoot plan", text: "Call the crew", tags: ["work", "film"]),
            NoteRecord(id: "2", title: "Groceries", text: "milk #home"),
            NoteRecord(id: "3", title: "Ideas", text: "nothing tagged"),
        ]
        XCTAssertEqual(NoteSearch.search(notes, query: "#work").map(\.note.id), ["1"])
        XCTAssertEqual(NoteSearch.search(notes, query: "#wo").map(\.note.id), ["1"])
        XCTAssertEqual(NoteSearch.search(notes, query: "#home").map(\.note.id), ["2"])
        XCTAssertEqual(NoteSearch.search(notes, query: "#film crew").map(\.note.id), ["1"])
        XCTAssertTrue(NoteSearch.search(notes, query: "#work milk").isEmpty)
        XCTAssertEqual(NoteSearch.search(notes, query: "#work").first?.snippets.first?.text, "#work #film")
        let tags = Palette.tags(in: notes).map(\.tag)
        XCTAssertTrue(tags.contains("work") && tags.contains("home"))
    }

    func testPriority() {
        XCTAssertEqual(Priority.edit(line: "Pay rent", to: .high).replacement, "‼️ ")
        XCTAssertEqual(Priority.edit(line: "Pay rent", to: .high).range, NSRange(location: 0, length: 0))
        // Same marker again toggles it off.
        let off = Priority.edit(line: "‼️ Pay rent", to: .high)
        XCTAssertEqual(off.replacement, "")
        XCTAssertEqual(off.range, NSRange(location: 0, length: ("‼️ " as NSString).length))
        // A different marker replaces it.
        XCTAssertEqual(Priority.edit(line: "‼️ Pay rent", to: .low).replacement, "⬇️ ")
        XCTAssertEqual(Priority.marker(atStartOf: "  ❗ later")?.priority, .medium)
        XCTAssertNil(Priority.marker(atStartOf: "Pay ‼️ rent"))
        XCTAssertEqual(Priority.low.marker, "\u{2B07}\u{FE0F}")
        XCTAssertEqual(Priority.marker(atStartOf: "🔽 older low marker")?.priority, .low)
        XCTAssertEqual(Priority.marker(atStartOf: "⬇ no variation selector")?.priority, .low)
        XCTAssertEqual(Priority.edit(line: "Pay rent", to: nil).replacement, "")
        let notes = [NoteRecord(id: "1", title: "A", text: "‼️ Pay rent"), NoteRecord(id: "2", title: "B", text: "‼ old style")]
        XCTAssertTrue(NoteSearch.search(notes, query: Priority.high.searchToken).map(\.note.id).contains("1"))
    }

    func testTemplateCharset() {
        XCTAssertEqual(TemplateHTML.pasteable("<div>😃 Shoot</div>"), "<meta charset=\"utf-8\"><div>😃 Shoot</div>")
        #if canImport(AppKit)
        let html = TemplateHTML.pasteable("<div>😃 Shoot</div>")
        let attr = try? NSAttributedString(data: Data(html.utf8), options: [.documentType: NSAttributedString.DocumentType.html], documentAttributes: nil)
        XCTAssertEqual(attr?.string.trimmingCharacters(in: .whitespacesAndNewlines), "😃 Shoot")
        #endif
    }
}
