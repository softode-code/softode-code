import Foundation
import GRDB

/// The app's own persistent library, kept in Application Support. Everything
/// extracted from the Kobo lands here first, which gives us:
///  - offline browsing (the window works with the device unplugged)
///  - idempotent syncs (INSERT OR IGNORE on stable Kobo IDs = dedupe)
///  - a durable record of what has been pushed to Anki
final class LibraryStore {

    private let dbQueue: DatabaseQueue

    init(databaseURL: URL) throws {
        dbQueue = try DatabaseQueue(path: databaseURL.path)
        try dbQueue.write { db in
            try db.execute(sql: """
                CREATE TABLE IF NOT EXISTS book (
                    volume_id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    author TEXT
                );
                CREATE TABLE IF NOT EXISTS highlight (
                    bookmark_id TEXT PRIMARY KEY,
                    volume_id TEXT NOT NULL,
                    text TEXT NOT NULL,
                    note TEXT,
                    chapter_progress REAL,
                    color INTEGER NOT NULL DEFAULT 0,
                    date_created TEXT,
                    first_seen_at TEXT NOT NULL
                );
                CREATE INDEX IF NOT EXISTS idx_highlight_volume ON highlight(volume_id);
                CREATE TABLE IF NOT EXISTS word (
                    word TEXT PRIMARY KEY COLLATE NOCASE,
                    book_title TEXT,
                    date_created TEXT,
                    definition TEXT,
                    in_anki INTEGER NOT NULL DEFAULT 0,
                    first_seen_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS sync_run (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    started_at TEXT NOT NULL,
                    trigger_kind TEXT NOT NULL,
                    highlights_added INTEGER NOT NULL DEFAULT 0,
                    words_added INTEGER NOT NULL DEFAULT 0,
                    notes_written INTEGER NOT NULL DEFAULT 0,
                    anki_added INTEGER NOT NULL DEFAULT 0,
                    error TEXT
                );
                """)
        }
    }

    // MARK: - Ingest (dedupe happens here)

    /// Upserts extracted rows. Returns how many highlights were genuinely new
    /// and which books gained them (those books get their notes re-exported).
    func ingest(highlights rows: [KoboHighlightRow]) throws
        -> (newHighlights: Int, changedVolumeIds: Set<String>) {
        var newCount = 0
        var changed: Set<String> = []
        let now = KoboDate.storageString(from: Date())

        try dbQueue.write { db in
            for row in rows {
                try db.execute(
                    sql: """
                        INSERT INTO book (volume_id, title, author) VALUES (?, ?, ?)
                        ON CONFLICT(volume_id) DO UPDATE
                        SET title = excluded.title, author = excluded.author
                        """,
                    arguments: [row.volumeId, row.bookTitle, row.bookAuthor])

                try db.execute(
                    sql: """
                        INSERT OR IGNORE INTO highlight
                        (bookmark_id, volume_id, text, note, chapter_progress,
                         color, date_created, first_seen_at)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                    arguments: [row.bookmarkId, row.volumeId, row.text, row.annotation,
                                row.chapterProgress, row.color, row.dateCreated, now])
                if db.changesCount > 0 {
                    newCount += 1
                    changed.insert(row.volumeId)
                }
            }
        }
        return (newCount, changed)
    }

    /// Upserts saved words. Returns the words that are genuinely new.
    func ingest(words rows: [KoboWordRow]) throws -> [String] {
        var newWords: [String] = []
        let now = KoboDate.storageString(from: Date())
        try dbQueue.write { db in
            for row in rows {
                try db.execute(
                    sql: """
                        INSERT OR IGNORE INTO word
                        (word, book_title, date_created, first_seen_at)
                        VALUES (?, ?, ?, ?)
                        """,
                    arguments: [row.word, row.bookTitle, row.dateCreated, now])
                if db.changesCount > 0 { newWords.append(row.word) }
            }
        }
        return newWords
    }

    // MARK: - Word enrichment / Anki bookkeeping

    func saveDefinition(_ definition: String, for word: String) throws {
        try dbQueue.write { db in
            try db.execute(sql: "UPDATE word SET definition = ? WHERE word = ?",
                           arguments: [definition, word])
        }
    }

    func markInAnki(_ words: [String]) throws {
        guard !words.isEmpty else { return }
        try dbQueue.write { db in
            for word in words {
                try db.execute(sql: "UPDATE word SET in_anki = 1 WHERE word = ?",
                               arguments: [word])
            }
        }
    }

    /// Words not yet delivered to Anki (retried each run until Anki accepts).
    func wordsPendingAnki() throws -> [SavedWord] {
        try fetchWords().filter { !$0.inAnki }
    }

    // MARK: - Fetch (UI + exporters)

    func fetchBooks() throws -> [Book] {
        try dbQueue.read { db in
            let sql = """
                SELECT b.volume_id, b.title, b.author,
                       COUNT(h.bookmark_id) AS cnt,
                       MAX(h.date_created) AS last_date
                FROM book b
                LEFT JOIN highlight h ON h.volume_id = b.volume_id
                GROUP BY b.volume_id
                HAVING cnt > 0
                ORDER BY last_date DESC
                """
            return try Row.fetchAll(db, sql: sql).map { row in
                Book(volumeId: row["volume_id"] ?? "",
                     title: row["title"] ?? "Untitled",
                     author: row["author"],
                     highlightCount: row["cnt"] ?? 0,
                     lastHighlightDate: KoboDate.parse(row["last_date"]))
            }
        }
    }

    func book(volumeId: String) throws -> Book? {
        try fetchBooks().first { $0.volumeId == volumeId }
    }

    func fetchHighlights(volumeId: String) throws -> [Highlight] {
        try dbQueue.read { db in
            let sql = """
                SELECT * FROM highlight WHERE volume_id = ?
                ORDER BY chapter_progress, date_created
                """
            return try Row.fetchAll(db, sql: sql, arguments: [volumeId]).map(Self.highlight(from:))
        }
    }

    func fetchWords() throws -> [SavedWord] {
        try dbQueue.read { db in
            let sql = "SELECT * FROM word ORDER BY word COLLATE NOCASE"
            return try Row.fetchAll(db, sql: sql).map { row in
                SavedWord(word: row["word"] ?? "",
                          bookTitle: row["book_title"],
                          dateCreated: KoboDate.parse(row["date_created"]),
                          definition: row["definition"],
                          inAnki: (row["in_anki"] as Int? ?? 0) != 0)
            }
        }
    }

    // MARK: - Sync history

    func record(_ outcome: SyncOutcome) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO sync_run
                    (started_at, trigger_kind, highlights_added, words_added,
                     notes_written, anki_added, error)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                arguments: [KoboDate.storageString(from: outcome.startedAt),
                            outcome.trigger.rawValue,
                            outcome.highlightsAdded, outcome.wordsAdded,
                            outcome.notesWritten, outcome.ankiAdded,
                            outcome.errors.isEmpty
                                ? nil : outcome.errors.joined(separator: " · ")])
        }
    }

    func fetchRuns(limit: Int = 100) throws -> [SyncRun] {
        try dbQueue.read { db in
            let sql = "SELECT * FROM sync_run ORDER BY id DESC LIMIT ?"
            return try Row.fetchAll(db, sql: sql, arguments: [limit]).map { row in
                SyncRun(id: row["id"] ?? 0,
                        startedAt: KoboDate.parse(row["started_at"]) ?? Date(),
                        trigger: SyncTrigger(rawValue: row["trigger_kind"] ?? "") ?? .manual,
                        highlightsAdded: row["highlights_added"] ?? 0,
                        wordsAdded: row["words_added"] ?? 0,
                        notesWritten: row["notes_written"] ?? 0,
                        ankiAdded: row["anki_added"] ?? 0,
                        error: row["error"])
            }
        }
    }

    // MARK: -

    private static func highlight(from row: Row) -> Highlight {
        Highlight(bookmarkId: row["bookmark_id"] ?? "",
                  volumeId: row["volume_id"] ?? "",
                  text: row["text"] ?? "",
                  note: row["note"],
                  chapterProgress: row["chapter_progress"],
                  color: row["color"] ?? 0,
                  dateCreated: KoboDate.parse(row["date_created"]))
    }
}
