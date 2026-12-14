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

    /// Notes that contain a link to the note with primary key `pk`.
    static func backlinks(toPrimaryKey pk: Int) throws -> (title: String, links: [Link]) {
        var db: OpaquePointer?
        let uri = "file:\(databaseURL.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? databaseURL.path)?mode=ro"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, let db else {
            throw BacklinkError.noAccess
        }
        defer { sqlite3_close(db) }

        func rows(_ sql: String, bind: Int? = nil, _ each: (OpaquePointer) -> Void) throws {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                throw BacklinkError.query(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            if let bind { sqlite3_bind_int64(stmt, 1, Int64(bind)) }
            while sqlite3_step(stmt) == SQLITE_ROW { each(stmt) }
        }
        func text(_ s: OpaquePointer, _ i: Int32) -> String {
            sqlite3_column_text(s, i).map { String(cString: $0) } ?? ""
        }

        var identifier = ""
        var title = ""
        try rows("SELECT ZIDENTIFIER, ZTITLE1 FROM ZICCLOUDSYNCINGOBJECT WHERE Z_PK = ?", bind: pk) { s in
            identifier = text(s, 0)
            title = text(s, 1)
        }
        guard !identifier.isEmpty else { throw BacklinkError.noteNotFound }

        var links: [Link] = []
        let sql = """
        SELECT n.Z_PK, n.ZTITLE1, d.ZDATA FROM ZICCLOUDSYNCINGOBJECT n
        JOIN ZICNOTEDATA d ON d.ZNOTE = n.Z_PK
        WHERE n.Z_PK != ? AND IFNULL(n.ZMARKEDFORDELETION, 0) = 0
        """
        try rows(sql, bind: pk) { s in
            guard let blob = sqlite3_column_blob(s, 2) else { return }
            let size = Int(sqlite3_column_bytes(s, 2))
            let raw = Data(bytes: blob, count: size)
            let data = Gzip.decompress(raw) ?? raw
            if Backlinks.data(data, references: identifier) {
                links.append(Link(primaryKey: Int(sqlite3_column_int64(s, 0)), title: text(s, 1)))
            }
        }
        return (title, links.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending })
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
