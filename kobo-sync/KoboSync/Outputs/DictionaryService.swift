import Foundation

/// Looks up word definitions via the free, keyless dictionaryapi.dev.
/// Best-effort: a miss or network hiccup returns nil and the card ships with
/// an empty definition the reader can fill in inside Anki.
enum DictionaryService {

    static func define(_ word: String) async -> String? {
        let cleaned = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard let encoded = cleaned.addingPercentEncoding(
                withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.dictionaryapi.dev/api/v2/entries/en/\(encoded)")
        else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return parse(data)
    }

    /// Formats up to two meanings as "(noun) a happy coincidence".
    static func parse(_ data: Data) -> String? {
        guard let entries = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let first = entries.first,
              let meanings = first["meanings"] as? [[String: Any]] else { return nil }

        var parts: [String] = []
        for meaning in meanings.prefix(2) {
            guard let definitions = meaning["definitions"] as? [[String: Any]],
                  let definition = definitions.first?["definition"] as? String else { continue }
            if let partOfSpeech = meaning["partOfSpeech"] as? String, !partOfSpeech.isEmpty {
                parts.append("(\(partOfSpeech)) \(definition)")
            } else {
                parts.append(definition)
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }
}
