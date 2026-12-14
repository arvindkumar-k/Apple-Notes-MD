import Foundation
import NoteMarkCore

/// Fetches a web page's title for pasted links. Only the pasted URL is requested.
enum LinkTitleFetcher {
    static func title(for urlString: String) async -> String? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 6)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
                     forHTTPHeaderField: "User-Agent")
        req.setValue("text/html", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
        if let type = http.value(forHTTPHeaderField: "Content-Type"), !type.lowercased().contains("html") { return nil }
        let head = data.prefix(512_000)
        let html = String(data: head, encoding: .utf8) ?? String(data: head, encoding: .isoLatin1) ?? ""
        return LinkTools.title(fromHTML: html)
    }
}
