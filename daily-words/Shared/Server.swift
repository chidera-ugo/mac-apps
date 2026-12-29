import Foundation

// Talks to the daily-words server. The address and key are built in from ~/.config/mac-apps/words.env.
enum Server {
    private static func setting(_ name: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: name) as? String ?? "").trimmingCharacters(in: .whitespaces)
    }
    static var url: URL? {
        let base = setting("WordsURL")
        return base.isEmpty ? nil : URL(string: base)?.appendingPathComponent("texts")
    }

    // The last list received, shown while offline.
    static var saved: [String] { UserDefaults.standard.stringArray(forKey: "words") ?? [] }

    // GET lists; POST and DELETE change one text. All return the full list.
    static func call(_ method: String = "GET", text: String? = nil) async throws -> [String] {
        guard let url else { throw URLError(.badURL) }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = method
        request.setValue("Bearer " + setting("WordsKey"), forHTTPHeaderField: "Authorization")
        if let text {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(["text": text])
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let words = try JSONDecoder().decode([String].self, from: data)
        UserDefaults.standard.set(words, forKey: "words")
        UserDefaults.standard.set(Date.now, forKey: "fetched")
        return words
    }
}
