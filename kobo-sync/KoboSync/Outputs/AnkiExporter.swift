import Foundation

/// Delivers vocabulary words to Anki.
///
/// Primary path: **AnkiConnect** (the desktop add-on listening on
/// `localhost:8765`) — cards appear live, no import step. If Anki isn't
/// running (or the user prefers files), falls back to a CSV that Anki's
/// File → Import understands.
struct AnkiExporter {

    struct DeliveryResult {
        var delivered: [String] = []   // words now known to be in Anki
        var error: String?
    }

    let settings: SyncSettings

    func deliver(words: [SavedWord]) async -> DeliveryResult {
        switch settings.ankiMode {
        case .ankiConnect:
            do {
                return try await pushViaAnkiConnect(words: words)
            } catch {
                // Anki closed / add-on missing: park a CSV so nothing is lost,
                // but do NOT mark words delivered — they retry next run.
                let csvNote: String
                do {
                    let url = try writeCSV(words: words)
                    csvNote = "wrote \(url.lastPathComponent) as a fallback"
                } catch {
                    csvNote = "CSV fallback also failed"
                }
                return DeliveryResult(
                    delivered: [],
                    error: "Anki unreachable (is Anki running with AnkiConnect?); \(csvNote).")
            }
        case .csv:
            do {
                let url = try writeCSV(words: words)
                return DeliveryResult(
                    delivered: words.map(\.word),
                    error: "Exported \(words.count) words to \(url.lastPathComponent) — import into Anki when ready.")
            } catch {
                return DeliveryResult(delivered: [], error: "CSV export failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - AnkiConnect

    private func pushViaAnkiConnect(words: [SavedWord]) async throws -> DeliveryResult {
        let client = AnkiConnectClient()
        _ = try await client.invoke("version")
        _ = try await client.invoke("createDeck", params: ["deck": settings.ankiDeck])
        try await ensureModel(client)

        let notes = words.map(notePayload(for:))
        let addable = try await client.invoke(
            "canAddNotes", params: ["notes": notes]) as? [Bool] ?? []

        var toAdd: [[String: Any]] = []
        var result = DeliveryResult()
        for (index, word) in words.enumerated() {
            if index < addable.count && addable[index] {
                toAdd.append(notes[index])
            } else {
                // Not addable == duplicate already in the deck: that still
                // counts as "in Anki" for our bookkeeping.
                result.delivered.append(word.word)
            }
        }
        if !toAdd.isEmpty {
            let ids = try await client.invoke("addNotes", params: ["notes": toAdd]) as? [Any] ?? []
            var added = 0
            for (offset, payload) in toAdd.enumerated() {
                let succeeded = offset < ids.count && !(ids[offset] is NSNull)
                if succeeded, let fields = payload["fields"] as? [String: String],
                   let word = fields["Word"] {
                    result.delivered.append(word)
                    added += 1
                }
            }
            if added < toAdd.count {
                result.error = "Anki accepted \(added) of \(toAdd.count) new cards."
            }
        }
        return result
    }

    private func ensureModel(_ client: AnkiConnectClient) async throws {
        let names = try await client.invoke("modelNames") as? [String] ?? []
        guard !names.contains(settings.ankiModel) else { return }
        _ = try await client.invoke("createModel", params: [
            "modelName": settings.ankiModel,
            "inOrderFields": ["Word", "Definition", "Book", "Date"],
            "css": """
                .card { font-family: Georgia, 'Times New Roman', serif; \
                font-size: 22px; text-align: center; color: #2b2622; \
                background-color: #fbf7f0; padding: 24px; }
                .word { font-size: 34px; font-weight: bold; }
                .meta { margin-top: 18px; font-size: 14px; color: #8a8075; \
                font-style: italic; }
                """,
            "cardTemplates": [[
                "Name": "Word → Definition",
                "Front": "<div class=word>{{Word}}</div>",
                "Back": """
                    {{FrontSide}}<hr id=answer>{{Definition}}\
                    <div class=meta>{{Book}}{{#Date}} · {{Date}}{{/Date}}</div>
                    """,
            ]],
        ])
    }

    private func notePayload(for word: SavedWord) -> [String: Any] {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        return [
            "deckName": settings.ankiDeck,
            "modelName": settings.ankiModel,
            "fields": [
                "Word": word.word,
                "Definition": word.definition ?? "",
                "Book": word.bookTitle ?? "",
                "Date": word.dateCreated.map(dateFormatter.string(from:)) ?? "",
            ],
            "tags": ["kobo-sync"],
            "options": ["allowDuplicate": false, "duplicateScope": "deck"],
        ]
    }

    // MARK: - CSV fallback

    /// Writes a UTF-8 CSV Anki can import (Word, Definition, Book, Date).
    func writeCSV(words: [SavedWord]) throws -> URL {
        let directory: URL
        if settings.csvExportPath.isEmpty {
            directory = FileManager.default.urls(
                for: .downloadsDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
        } else {
            directory = URL(fileURLWithPath:
                (settings.csvExportPath as NSString).expandingTildeInPath)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd-HHmm"
        let url = directory.appendingPathComponent(
            "kobo-words-\(stamp.string(from: Date())).csv")

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var lines = ["Word,Definition,Book,Date"]
        for word in words {
            lines.append([
                word.word,
                word.definition ?? "",
                word.bookTitle ?? "",
                word.dateCreated.map(dateFormatter.string(from:)) ?? "",
            ].map(Self.csvEscape).joined(separator: ","))
        }
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func csvEscape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }
}

/// Thin JSON-RPC-ish client for the AnkiConnect add-on.
struct AnkiConnectClient {
    var endpoint = URL(string: "http://127.0.0.1:8765")!

    enum AnkiError: LocalizedError {
        case api(String)
        case badResponse

        var errorDescription: String? {
            switch self {
            case .api(let message): return "AnkiConnect: \(message)"
            case .badResponse: return "AnkiConnect returned an unreadable response."
            }
        }
    }

    @discardableResult
    func invoke(_ action: String, params: [String: Any] = [:]) async throws -> Any? {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 5
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "action": action, "version": 6, "params": params,
        ])
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AnkiError.badResponse
        }
        if let error = object["error"] as? String {
            throw AnkiError.api(error)
        }
        return object["result"]
    }
}
