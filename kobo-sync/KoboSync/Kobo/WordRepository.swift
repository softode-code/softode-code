import Foundation
import GRDB

/// A saved word ("My Words") as read from the Kobo database.
struct KoboWordRow {
    let word: String
    let volumeId: String?
    let dateCreated: String?
    let bookTitle: String?
}

enum WordRepository {

    /// Fetches the "My Words" vocabulary list. The `WordList` table only
    /// exists on firmware 4.26+ with the My Words beta feature enabled, so
    /// its absence is not an error — just an empty list.
    static func fetchAll(_ dbQueue: DatabaseQueue) throws -> [KoboWordRow] {
        try dbQueue.read { db in
            let exists = try Row.fetchOne(
                db,
                sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'WordList'"
            ) != nil
            guard exists else { return [] }

            let sql = """
                SELECT
                    w.Text        AS word,
                    w.VolumeId    AS volumeId,
                    w.DateCreated AS dateCreated,
                    c.Title       AS title
                FROM WordList w
                LEFT JOIN content c ON c.ContentID = w.VolumeId
                ORDER BY w.Text COLLATE NOCASE
                """
            return try Row.fetchAll(db, sql: sql).compactMap { row in
                guard let word: String = row["word"],
                      !word.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
                let volumeId: String? = row["volumeId"]
                let title: String? = row["title"]
                return KoboWordRow(
                    word: word.trimmingCharacters(in: .whitespacesAndNewlines),
                    volumeId: volumeId,
                    dateCreated: row["dateCreated"],
                    bookTitle: title?.isEmpty == false
                        ? title
                        : volumeId.map(KoboVolumeID.fallbackTitle(from:))
                )
            }
        }
    }
}
