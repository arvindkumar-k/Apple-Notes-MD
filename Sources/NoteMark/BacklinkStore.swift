import Foundation
import SQLite3
import NoteMarkCore

/// Finds notes that link to a note by reading Notes' database read-only.
/// Needs Full Disk Access; nothing else in NoteMark does.
enum BacklinkStore {
    static var databaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.com.apple.notes/NoteStore.sqlite")
    }

    static var hasFullDiskAccess: Bool {
        guard let h = try? FileHandle(forReadingFrom: databaseURL) else { return false }
        defer { try? h.close() }
        return (try? h.read(upToCount: 1)) != nil
    }

    enum BacklinkError: Error, LocalizedError {
        case noAccess, query(String), noteNotFound
        var errorDescription: String? {
            switch self {
            case .noAccess: return "NoteMark needs Full Disk Access to find backlinks."
            case .query(let m): return "Couldn't read the Notes database (\(m))."
            case .noteNotFound: return "Couldn't find the current note."
            }
        }
    }

    struct Link { let primaryKey: Int; let title: String }

    static let linkUTI = "com.apple.notes.inlinetextattachment.link"
    static let hashtagUTI = "com.apple.notes.inlinetextattachment.hashtag"

    /// A read-only connection to Notes' database.
    private final class DB {
        let handle: OpaquePointer
        init() throws {
            var db: OpaquePointer?
            let path = BacklinkStore.databaseURL.path
            let uri = "file:\(path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path)?mode=ro"
            guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, let db else {
                throw BacklinkError.noAccess
            }
            handle = db
            sqlite3_busy_timeout(db, 500)
        }
        deinit { sqlite3_close(handle) }

        func rows(_ sql: String, bind: [Int] = [], _ each: (OpaquePointer) -> Void) throws {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                throw BacklinkError.query(String(cString: sqlite3_errmsg(handle)))
            }
            defer { sqlite3_finalize(stmt) }
            for (i, v) in bind.enumerated() { sqlite3_bind_int64(stmt, Int32(i + 1), Int64(v)) }
            while sqlite3_step(stmt) == SQLITE_ROW { each(stmt) }
        }

        func text(_ s: OpaquePointer, _ i: Int32) -> String {
            sqlite3_column_text(s, i).map { String(cString: $0) } ?? ""
        }

        private var columnCache: Set<String>?
        var columns: Set<String> {
            if let columnCache { return columnCache }
            var c = Set<String>()
            try? rows("PRAGMA table_info(ZICCLOUDSYNCINGOBJECT)") { s in c.insert(text(s, 1)) }
            columnCache = c
            return c
        }

        /// Every live note with its (decompressed) body data.
        func noteBodies(excluding pk: Int = -1, _ each: (Int, String, Data) -> Void) throws {
            let sql = """
            SELECT n.Z_PK, n.ZTITLE1, d.ZDATA FROM ZICCLOUDSYNCINGOBJECT n
            JOIN ZICNOTEDATA d ON d.ZNOTE = n.Z_PK
            WHERE n.Z_PK != ? AND IFNULL(n.ZMARKEDFORDELETION, 0) = 0
            """
            try rows(sql, bind: [pk]) { s in
                guard let blob = sqlite3_column_blob(s, 2) else { return }
                let raw = Data(bytes: blob, count: Int(sqlite3_column_bytes(s, 2)))
                each(Int(sqlite3_column_int64(s, 0)), text(s, 1), Gzip.decompress(raw) ?? raw)
            }
        }

        struct Inline { let identifier: String; let altText: String; let token: String; let notePK: Int? }

        /// Inline attachments (note links made with ">>", tags) of one kind.
        /// Notes keeps these as separate rows; the note body only holds their identifier.
        func inlineAttachments(uti: String) -> [Inline] {
            let cols = columns
            guard cols.contains("ZTYPEUTI1") else { return [] }
            let alt = cols.contains("ZALTTEXT") ? "ZALTTEXT" : "NULL"
            let token = cols.contains("ZTOKENCONTENTIDENTIFIER") ? "ZTOKENCONTENTIDENTIFIER" : "NULL"
            let note = cols.contains("ZNOTE1") ? "ZNOTE1" : "NULL"
            var out: [Inline] = []
            let sql = """
            SELECT ZIDENTIFIER, \(alt), \(token), \(note) FROM ZICCLOUDSYNCINGOBJECT
            WHERE ZTYPEUTI1 = '\(uti)' AND IFNULL(ZMARKEDFORDELETION, 0) = 0
            """
            try? rows(sql) { s in
                let pk = sqlite3_column_type(s, 3) == SQLITE_NULL ? nil : Int(sqlite3_column_int64(s, 3))
                out.append(Inline(identifier: text(s, 0), altText: text(s, 1), token: text(s, 2), notePK: pk))
            }
            return out.filter { !$0.identifier.isEmpty }
        }
    }

    /// Notes that contain a link to the note with primary key `pk`.
    ///
    /// Two kinds of link count: links made with Notes' own ">>" picker, which
    /// Notes stores as inline attachments pointing at `applenotes:note/<id>`,
    /// and pasted `applenotes:` URLs, which sit in the note body itself.
    static func backlinks(toPrimaryKey pk: Int) throws -> (title: String, links: [Link]) {
        let db = try DB()
        var identifier = ""
        var title = ""
        try db.rows("SELECT ZIDENTIFIER, ZTITLE1 FROM ZICCLOUDSYNCINGOBJECT WHERE Z_PK = ?", bind: [pk]) { s in
            identifier = db.text(s, 0)
            title = db.text(s, 1)
        }
        guard !identifier.isEmpty else { throw BacklinkError.noteNotFound }

        let target = identifier.lowercased()
        let inline = db.inlineAttachments(uti: linkUTI).filter { $0.token.lowercased().contains(target) }
        var linkingPKs = Set(inline.compactMap(\.notePK))
        let unresolved = inline.filter { $0.notePK == nil }.map(\.identifier)

        var titles: [Int: String] = [:]
        try db.noteBodies(excluding: pk) { notePK, noteTitle, data in
            titles[notePK] = noteTitle
            if linkingPKs.contains(notePK) { return }
            if Backlinks.data(data, references: identifier)
                || unresolved.contains(where: { Backlinks.data(data, references: $0) }) {
                linkingPKs.insert(notePK)
            }
        }
        linkingPKs.remove(pk)
        let links = linkingPKs.compactMap { p in titles[p].map { Link(primaryKey: p, title: $0) } }
        Log.write("backlinks: \(inline.count) inline links to this note, \(links.count) linking notes")
        return (title, links.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending })
    }

    /// Notes' own tags for every note, keyed by note primary key.
    static func tagsByNote() -> [Int: [String]] {
        guard let db = try? DB() else { return [:] }
        let tags = db.inlineAttachments(uti: hashtagUTI)
        guard !tags.isEmpty else { return [:] }
        func name(_ t: DB.Inline) -> String {
            let raw = t.altText.isEmpty ? t.token : t.altText
            return raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        }
        var out: [Int: [String]] = [:]
        var unresolved: [DB.Inline] = []
        for t in tags where !name(t).isEmpty {
            if let pk = t.notePK { out[pk, default: []].append(name(t)) } else { unresolved.append(t) }
        }
        if !unresolved.isEmpty {
            try? db.noteBodies { pk, _, data in
                for t in unresolved where Backlinks.data(data, references: t.identifier) {
                    out[pk, default: []].append(name(t))
                }
            }
        }
        return out.mapValues { Array(Set($0)).sorted() }
    }
}

enum Gzip {
    /// Inflates a gzip member. Notes stores note bodies this way.
    static func decompress(_ data: Data) -> Data? {
        let b = [UInt8](data)
        guard b.count > 18, b[0] == 0x1f, b[1] == 0x8b, b[2] == 8 else { return nil }
        let flags = b[3]
        var i = 10
        if flags & 0x04 != 0 { guard i + 2 <= b.count else { return nil }; i += 2 + (Int(b[i]) | (Int(b[i + 1]) << 8)) }
        if flags & 0x08 != 0 { while i < b.count && b[i] != 0 { i += 1 }; i += 1 }
        if flags & 0x10 != 0 { while i < b.count && b[i] != 0 { i += 1 }; i += 1 }
        if flags & 0x02 != 0 { i += 2 }
        guard i < b.count - 8 else { return nil }
        let deflated = Data(b[i..<(b.count - 8)])
        return try? (deflated as NSData).decompressed(using: .zlib) as Data
    }
}
