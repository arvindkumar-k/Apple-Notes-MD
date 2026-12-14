import AppKit
import NoteMarkCore

/// Reads notes through Notes' AppleScript dictionary (needs the Automation
/// permission, which macOS asks for the first time). Runs off the main thread.
final class NotesLibrary: @unchecked Sendable {
    static let shared = NotesLibrary()

    private let queue = DispatchQueue(label: "notemark.library", qos: .userInitiated)
    private let lock = NSLock()
    private var _notes: [NoteRecord] = []
    private var _templates: [NoteRecord] = []
    private var refreshing = false

    var cachedNotes: [NoteRecord] { lock.lock(); defer { lock.unlock() }; return _notes }
    var cachedTemplates: [NoteRecord] { lock.lock(); defer { lock.unlock() }; return _templates }

    enum LibraryError: Error { case script(String) }

    private static func quote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private func run(_ source: String) throws -> NSAppleEventDescriptor {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { throw LibraryError.script("compile") }
        let result = script.executeAndReturnError(&error)
        if let error { throw LibraryError.script(error[NSAppleScript.errorMessage] as? String ?? "\(error)") }
        return result
    }

    private static func strings(_ d: NSAppleEventDescriptor?) -> [String] {
        guard let d, d.numberOfItems > 0 else { return [] }
        return (1...d.numberOfItems).map { d.atIndex($0)?.stringValue ?? "" }
    }

    // MARK: Index

    /// Reloads every note's title and text. `completion` runs on the main thread.
    func refreshIndex(_ completion: (@MainActor ([NoteRecord], String?) -> Void)? = nil) {
        queue.async {
            let source = """
            tell application "Notes"
                set theIDs to id of every note
                set theNames to name of every note
                set theTexts to plaintext of every note
            end tell
            return {theIDs, theNames, theTexts}
            """
            var errorMessage: String?
            do {
                let d = try self.run(source)
                let ids = Self.strings(d.atIndex(1))
                let names = Self.strings(d.atIndex(2))
                let texts = Self.strings(d.atIndex(3))
                let count = min(ids.count, names.count, texts.count)
                let notes = (0..<count).map { NoteRecord(id: ids[$0], title: names[$0], text: texts[$0]) }
                self.lock.lock(); self._notes = notes; self.lock.unlock()
            } catch {
                errorMessage = "\(error)"
            }
            let notes = self.cachedNotes
            DispatchQueue.main.async { MainActor.assumeIsolated { completion?(notes, errorMessage) } }
        }
    }

    func refreshTemplates(_ completion: (@MainActor ([NoteRecord]) -> Void)? = nil) {
        let folder = Prefs.templatesFolder
        queue.async {
            let source = """
            tell application "Notes"
                set theIDs to {}
                set theNames to {}
                repeat with f in (every folder whose name is \(Self.quote(folder)))
                    set theIDs to theIDs & (id of every note of f)
                    set theNames to theNames & (name of every note of f)
                end repeat
            end tell
            return {theIDs, theNames}
            """
            if let d = try? self.run(source) {
                let ids = Self.strings(d.atIndex(1))
                let names = Self.strings(d.atIndex(2))
                let t = zip(ids, names).map { NoteRecord(id: $0.0, title: $0.1, text: "") }
                self.lock.lock(); self._templates = t; self.lock.unlock()
            }
            let t = self.cachedTemplates
            DispatchQueue.main.async { MainActor.assumeIsolated { completion?(t) } }
        }
    }

    // MARK: Single notes

    func body(ofNote id: String) async -> String? {
        await withCheckedContinuation { cont in
            queue.async {
                let d = try? self.run("tell application \"Notes\" to get body of note id \(Self.quote(id))")
                cont.resume(returning: d?.stringValue)
            }
        }
    }

    /// The id of the note open in Notes right now.
    func currentNoteID() async -> String? {
        await withCheckedContinuation { cont in
            queue.async {
                let d = try? self.run("tell application \"Notes\" to get id of item 1 of (get selection)")
                cont.resume(returning: d?.stringValue)
            }
        }
    }

    func refreshFolders(_ completion: (@MainActor ([NoteRecord]) -> Void)? = nil) {
        queue.async {
            var folders: [NoteRecord] = []
            if let d = try? self.run("""
            tell application "Notes"
                return {id of every folder, name of every folder}
            end tell
            """) {
                let ids = Self.strings(d.atIndex(1))
                let names = Self.strings(d.atIndex(2))
                folders = zip(ids, names).map { NoteRecord(id: $0.0, title: $0.1, text: "") }
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { completion?(folders) } }
        }
    }

    func show(folderID: String) {
        queue.async {
            _ = try? self.run("""
            tell application "Notes"
                show folder id \(Self.quote(folderID))
                activate
            end tell
            """)
        }
    }

    func show(noteID: String) {
        queue.async {
            _ = try? self.run("""
            tell application "Notes"
                show note id \(Self.quote(noteID))
                activate
            end tell
            """)
        }
    }
}
