import Foundation
import GRDB

/// Safe access to the Kobo device database.
///
/// The golden rule: **never open the live database on the device.** Kobo's
/// firmware keeps `KoboReader.sqlite` in WAL mode, and opening it in place —
/// even "read-only" — can trigger WAL recovery writes and corrupt the reader's
/// library. Instead we copy the database (plus its `-wal`/`-shm` sidecars) to a
/// private temp directory and only ever open that staged copy.
enum KoboDatabase {

    enum KoboDatabaseError: LocalizedError {
        case databaseNotFound(URL)

        var errorDescription: String? {
            switch self {
            case .databaseNotFound(let url):
                return "No Kobo database found at \(url.path)"
            }
        }
    }

    /// Relative path of the database on a mounted Kobo volume.
    static let devicePath = ".kobo/KoboReader.sqlite"

    /// Returns the database URL on a mounted volume, if present.
    static func findDatabase(onVolume volume: URL) -> URL? {
        let url = volume.appendingPathComponent(devicePath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Copies the database and its WAL sidecars into a fresh temp directory
    /// and returns the URL of the copied database. Caller cleans up via
    /// `removeStagedCopy(_:)`.
    static func stageCopy(of databaseURL: URL) throws -> URL {
        let fm = FileManager.default
        guard fm.fileExists(atPath: databaseURL.path) else {
            throw KoboDatabaseError.databaseNotFound(databaseURL)
        }

        let stagingDir = fm.temporaryDirectory
            .appendingPathComponent("KoboSync-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)

        let destination = stagingDir.appendingPathComponent(databaseURL.lastPathComponent)
        try fm.copyItem(at: databaseURL, to: destination)

        // Copy WAL sidecars when present so uncommitted-to-main-file pages
        // (recent highlights!) are visible in the copy.
        for suffix in ["-wal", "-shm"] {
            let sidecar = URL(fileURLWithPath: databaseURL.path + suffix)
            if fm.fileExists(atPath: sidecar.path) {
                try? fm.copyItem(at: sidecar, to: URL(fileURLWithPath: destination.path + suffix))
            }
        }
        return destination
    }

    /// Opens a staged copy. The copy is ours, so a normal open is safe — and
    /// necessary: SQLite may need to replay the copied WAL, which a strictly
    /// read-only connection would refuse to do.
    static func open(stagedCopy url: URL) throws -> DatabaseQueue {
        try DatabaseQueue(path: url.path)
    }

    /// Removes the temp directory containing a staged copy.
    static func removeStagedCopy(_ stagedDatabaseURL: URL) {
        try? FileManager.default.removeItem(at: stagedDatabaseURL.deletingLastPathComponent())
    }
}
