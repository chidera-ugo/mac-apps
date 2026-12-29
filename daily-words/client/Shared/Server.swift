import Foundation

// One text, and when and by whom it was added. An older server sends bare strings.
struct Word: Codable {
    var text: String
    var added_at: Double?
    var added_by: String?

    init(text: String) { self.text = text }

    init(from decoder: Decoder) throws {
        if let text = try? decoder.singleValueContainer().decode(String.self) {
            self.text = text
            return
        }
        let values = try decoder.container(keyedBy: CodingKeys.self)
        text = try values.decode(String.self, forKey: .text)
        added_at = try values.decodeIfPresent(Double.self, forKey: .added_at)
        added_by = try values.decodeIfPresent(String.self, forKey: .added_by)
    }

    private enum CodingKeys: CodingKey { case text, added_at, added_by }

    // "Ada · 29 Dec 2026 at 15:02", or nil when neither is known.
    var note: String? {
        let when = added_at.map { Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .shortened) }
        let parts = [added_by, when].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// Talks to the daily-words server. The address and key are built in from ~/.config/mac-apps/words.env.
enum Server {
    private static func setting(_ name: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: name) as? String ?? "").trimmingCharacters(in: .whitespaces)
    }
    static var url: URL? {
        let base = setting("WordsURL")
        return base.isEmpty ? nil : URL(string: base)?.appendingPathComponent("texts")
    }

    // The last list received, shown at once and while offline.
    static var saved: [Word] {
        if let data = UserDefaults.standard.data(forKey: "entries"),
           let words = try? JSONDecoder().decode([Word].self, from: data) { return words }
        return (UserDefaults.standard.stringArray(forKey: "words") ?? []).map { Word(text: $0) } // saved by an older build
    }

    // GET lists; POST adds, PUT replaces `old`, DELETE removes. All return the full list.
    static func call(_ method: String = "GET", text: String? = nil, old: String? = nil) async throws -> [Word] {
        guard let url else { throw URLError(.badURL) }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = method
        request.setValue("Bearer " + setting("WordsKey"), forHTTPHeaderField: "Authorization")
        if let text {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            var body = ["text": text]
            if method == "POST" { body["by"] = NSFullUserName() }
            body["old"] = old
            request.httpBody = try JSONEncoder().encode(body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let words = try JSONDecoder().decode([Word].self, from: data)
        UserDefaults.standard.set(try? JSONEncoder().encode(words), forKey: "entries")
        UserDefaults.standard.set(Date.now, forKey: "fetched")
        return words
    }
}
