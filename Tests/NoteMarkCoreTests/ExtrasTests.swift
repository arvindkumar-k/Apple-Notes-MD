import XCTest
@testable import NoteMarkCore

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
}
