import Foundation

/// Renders one Markdown note per book into the Obsidian vault.
///
/// Notes are rebuilt in full from all of a book's highlights on every export,
/// but only the **managed region** between the `kobo-sync:start/end` markers
/// is ever replaced in an existing file — the reader's own prose above and
/// below the markers survives every re-sync.
struct ObsidianExporter {

    static let startMarker = "<!-- kobo-sync:start -->"
    static let endMarker = "<!-- kobo-sync:end -->"

    let vaultURL: URL
    let subfolder: String
    let template: String

    // MARK: - Export

    /// Renders and writes the note for a book; returns the file URL.
    @discardableResult
    func export(book: Book, highlights: [Highlight]) throws -> URL {
        let folder = subfolder.isEmpty
            ? vaultURL
            : vaultURL.appendingPathComponent(subfolder, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let fileURL = folder.appendingPathComponent(Self.fileName(for: book))
        let rendered = TemplateEngine.render(
            template, context: Self.context(book: book, highlights: highlights))

        let output: String
        if let existing = try? String(contentsOf: fileURL, encoding: .utf8) {
            output = Self.merge(existing: existing, rendered: rendered)
        } else {
            output = rendered
        }
        try output.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }

    // MARK: - Managed-region merge

    /// Splices the rendered managed region into an existing file, leaving
    /// everything outside the markers untouched.
    static func merge(existing: String, rendered: String) -> String {
        guard let renderedRegion = region(of: rendered) else {
            // Template without markers: the whole file is generated content.
            return rendered
        }
        guard let existingStart = existing.range(of: startMarker),
              let existingEnd = existing.range(of: endMarker),
              existingStart.lowerBound <= existingEnd.lowerBound else {
            // Existing file has no managed region (or a broken one): append
            // the fresh region rather than destroying the reader's prose.
            return existing.trimmingCharacters(in: .whitespacesAndNewlines)
                + "\n\n" + renderedRegion + "\n"
        }
        return existing.replacingCharacters(
            in: existingStart.lowerBound..<existingEnd.upperBound,
            with: renderedRegion)
    }

    private static func region(of text: String) -> String? {
        guard let start = text.range(of: startMarker),
              let end = text.range(of: endMarker),
              start.lowerBound <= end.lowerBound else { return nil }
        return String(text[start.lowerBound..<end.upperBound])
    }

    // MARK: - Template context

    static func context(book: Book, highlights: [Highlight]) -> [String: Any] {
        let noteDate: DateFormatter = {
            let f = DateFormatter()
            f.dateStyle = .medium
            f.timeStyle = .none
            return f
        }()
        let syncDate: DateFormatter = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"
            return f
        }()

        let highlightDicts: [[String: Any]] = highlights.map { highlight in
            var dict: [String: Any] = [
                "text": highlight.text,
                "colorName": KoboHighlightColor.name(for: highlight.color),
            ]
            if let note = highlight.note, !note.isEmpty { dict["note"] = note }
            if let location = highlight.location { dict["location"] = location }
            if let date = highlight.dateCreated { dict["date"] = noteDate.string(from: date) }
            let meta = [dict["location"] as? String, dict["date"] as? String]
                .compactMap { $0 }
                .joined(separator: " · ")
            if !meta.isEmpty { dict["meta"] = meta }
            return dict
        }

        return [
            "book": [
                "title": book.title,
                "titleYaml": book.title.replacingOccurrences(of: "\"", with: "\\\""),
                "author": book.author ?? "",
                "highlightCount": highlights.count,
            ] as [String: Any],
            "highlights": highlightDicts,
            "syncDate": syncDate.string(from: Date()),
        ]
    }

    /// Sample context that powers the live preview in the template editor.
    static func sampleContext() -> [String: Any] {
        let book = Book(volumeId: "sample", title: "The Name of the Wind",
                        author: "Patrick Rothfuss", highlightCount: 2,
                        lastHighlightDate: Date())
        let highlights = [
            Highlight(bookmarkId: "1", volumeId: "sample",
                      text: "Words are pale shadows of forgotten names. As names have power, words have power.",
                      note: nil, chapterProgress: 0.12, color: 0, dateCreated: Date()),
            Highlight(bookmarkId: "2", volumeId: "sample",
                      text: "It's the questions we can't answer that teach us the most.",
                      note: "Curiosity as the engine of the whole book.",
                      chapterProgress: 0.34, color: 2, dateCreated: Date()),
        ]
        return context(book: book, highlights: highlights)
    }

    // MARK: - File naming

    static func fileName(for book: Book) -> String {
        var name = book.title.isEmpty ? "Untitled" : book.title
        // Strip characters that are illegal in file names or special to
        // Obsidian links.
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|#^[]")
        name = name.components(separatedBy: forbidden).joined(separator: " ")
        name = name.replacingOccurrences(
            of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        if name.isEmpty { name = "Untitled" }
        if name.count > 120 { name = String(name.prefix(120)) }
        return name + ".md"
    }
}

/// Kobo colour-highlight codes (colour-capable devices; monochrome readers
/// always store 0). Mapped to warm "physical marker" names used by both the
/// UI swatches and templates.
enum KoboHighlightColor {
    static func name(for code: Int) -> String {
        switch code {
        case 1: return "coral"
        case 2: return "green"
        case 3: return "blue"
        default: return "yellow"
        }
    }
}
