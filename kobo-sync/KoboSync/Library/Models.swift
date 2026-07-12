import Foundation

/// A book in the app's own library store.
struct Book: Identifiable, Hashable {
    let volumeId: String
    let title: String
    let author: String?
    let highlightCount: Int
    let lastHighlightDate: Date?

    var id: String { volumeId }
}

/// A highlight (optionally carrying the reader's note) in the library store.
struct Highlight: Identifiable, Hashable {
    let bookmarkId: String
    let volumeId: String
    let text: String
    let note: String?
    let chapterProgress: Double?
    let color: Int
    let dateCreated: Date?

    var id: String { bookmarkId }

    /// "42%" style location string derived from chapter progress.
    var location: String? {
        guard let chapterProgress else { return nil }
        return "\(Int((chapterProgress * 100).rounded()))%"
    }
}

/// A saved vocabulary word in the library store.
struct SavedWord: Identifiable, Hashable {
    let word: String
    let bookTitle: String?
    let dateCreated: Date?
    let definition: String?
    let inAnki: Bool

    var id: String { word }
}

/// A recorded sync run for the History view.
struct SyncRun: Identifiable, Hashable {
    let id: Int64
    let startedAt: Date
    let trigger: SyncTrigger
    let highlightsAdded: Int
    let wordsAdded: Int
    let notesWritten: Int
    let ankiAdded: Int
    let error: String?
}

enum SyncTrigger: String {
    case deviceConnected = "device"
    case manual = "manual"
    case debugFile = "file"

    var label: String {
        switch self {
        case .deviceConnected: return "Kobo connected"
        case .manual: return "Manual sync"
        case .debugFile: return "Synced from file"
        }
    }
}

/// Result of one sync run, used for notifications and history.
struct SyncOutcome {
    var trigger: SyncTrigger
    var startedAt = Date()
    var highlightsAdded = 0
    var wordsAdded = 0
    var notesWritten = 0
    var ankiAdded = 0
    var errors: [String] = []

    var isNoop: Bool { highlightsAdded == 0 && wordsAdded == 0 && errors.isEmpty }

    var summary: String {
        var parts: [String] = []
        if highlightsAdded > 0 {
            parts.append("\(highlightsAdded) highlight\(highlightsAdded == 1 ? "" : "s")")
        }
        if wordsAdded > 0 {
            parts.append("\(wordsAdded) word\(wordsAdded == 1 ? "" : "s")")
        }
        if parts.isEmpty { return "Everything already up to date" }
        return "Synced " + parts.joined(separator: ", ")
    }
}
