import Foundation
import GRDB

/// A highlight/annotation row as read from the Kobo database.
struct KoboHighlightRow {
    let bookmarkId: String
    let volumeId: String
    let text: String
    let annotation: String?
    let chapterProgress: Double?
    let color: Int
    let dateCreated: String?
    let bookTitle: String
    let bookAuthor: String?
}

enum HighlightRepository {

    /// Fetches every highlight/annotation, joined to book metadata.
    ///
    /// Schema notes (varies by firmware):
    /// - `Bookmark.Text` is the highlighted passage; `Bookmark.Annotation` is
    ///   the reader's own note attached to it.
    /// - `content` holds one row per book *and* per chapter; joining
    ///   `content.ContentID = Bookmark.VolumeID` selects the book-level row.
    /// - `Bookmark.Color` only exists on colour-capable firmware.
    /// - Dogears (page corners) have no `Text` and are excluded.
    static func fetchAll(_ dbQueue: DatabaseQueue) throws -> [KoboHighlightRow] {
        try dbQueue.read { db in
            let hasColor = try columnExists(db, table: "Bookmark", column: "Color")
            let colorExpr = hasColor ? "b.Color" : "0"
            let sql = """
                SELECT
                    b.BookmarkID       AS bookmarkId,
                    b.VolumeID         AS volumeId,
                    b.Text             AS text,
                    b.Annotation       AS annotation,
                    b.ChapterProgress  AS chapterProgress,
                    \(colorExpr)       AS color,
                    b.DateCreated      AS dateCreated,
                    c.Title            AS title,
                    c.Attribution      AS author
                FROM Bookmark b
                LEFT JOIN content c ON c.ContentID = b.VolumeID
                WHERE b.Text IS NOT NULL
                  AND TRIM(b.Text) <> ''
                  AND (b.Type IS NULL OR b.Type IN ('highlight', 'annotation', 'note'))
                ORDER BY c.Title, b.ChapterProgress, b.DateCreated
                """
            return try Row.fetchAll(db, sql: sql).map { row in
                let volumeId: String = row["volumeId"] ?? ""
                let title: String? = row["title"]
                let annotation: String? = row["annotation"]
                return KoboHighlightRow(
                    bookmarkId: row["bookmarkId"] ?? UUID().uuidString,
                    volumeId: volumeId,
                    text: (row["text"] as String? ?? "")
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                    annotation: annotation?.isEmpty == true ? nil : annotation,
                    chapterProgress: row["chapterProgress"],
                    color: row["color"] ?? 0,
                    dateCreated: row["dateCreated"],
                    bookTitle: title?.isEmpty == false
                        ? title! : KoboVolumeID.fallbackTitle(from: volumeId),
                    bookAuthor: row["author"]
                )
            }
        }
    }

    static func columnExists(_ db: Database, table: String, column: String) throws -> Bool {
        let rows = try Row.fetchAll(db, sql: "PRAGMA table_info(\(table))")
        return rows.contains { ($0["name"] as String?) == column }
    }
}
