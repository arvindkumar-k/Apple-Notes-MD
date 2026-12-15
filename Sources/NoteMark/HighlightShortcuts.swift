import Foundation

/// Optional route for highlight colours: if the user has shortcuts named
/// "NoteMark Highlight Purple" (Pink, Orange, Mint, Blue) that run Notes'
/// "Apply Highlight Color to Selected Text" action, NoteMark runs them instead
/// of driving the Aa panel.
enum HighlightShortcuts {
    static func name(for color: HighlightColor) -> String { "NoteMark Highlight \(color.rawValue)" }

    private static var cached: (names: Set<String>, at: Date)?

    private static func shell(_ args: [String]) async -> (status: Int32, out: String) {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
                p.arguments = args
                let pipe = Pipe()
                p.standardOutput = pipe
                p.standardError = Pipe()
                do { try p.run() } catch { cont.resume(returning: (-1, "")); return }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                cont.resume(returning: (p.terminationStatus, String(decoding: data, as: UTF8.self)))
            }
        }
    }

    private static func installed() async -> Set<String> {
        if let c = cached, Date().timeIntervalSince(c.at) < 60 { return c.names }
        let (_, out) = await shell(["list"])
        let names = Set(out.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) })
            .filter { $0.hasPrefix("NoteMark Highlight") }
        cached = (names, Date())
        return names
    }

    /// Runs the colour's shortcut; false when it isn't installed or fails.
    static func run(_ color: HighlightColor) async -> Bool {
        let n = name(for: color)
        guard await installed().contains(n) else { return false }
        let (status, _) = await shell(["run", n])
        Log.write("highlight: ran shortcut \"\(n)\" (status \(status))")
        return status == 0
    }
}
