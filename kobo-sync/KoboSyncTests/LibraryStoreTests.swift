import XCTest
@testable import KoboSync

final class LibraryStoreTests: XCTestCase {

    private var store: LibraryStore!
    private var databaseURL: URL!

    override func setUpWithError() throws {
        databaseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("KoboSyncStoreTests-\(UUID().uuidString).sqlite")
        store = try LibraryStore(databaseURL: databaseURL)
    }

    override func tearDownWithError() throws {
        store = nil
        try? FileManager.default.removeItem(at: databaseURL)
    }

    private func highlightRow(_ id: String, volume: String = "vol-1",
                              text: String = "Some passage.") -> KoboHighlightRow {
        KoboHighlightRow(bookmarkId: id, volumeId: volume, text: text,
                         annotation: nil, chapterProgress: 0.3, color: 0,
                         dateCreated: "2026-07-01T10:00:00.000",
                         bookTitle: "Test Book", bookAuthor: "An Author")
    }

    func testIngestDeduplicatesHighlights() throws {
        let rows = [highlightRow("h1"), highlightRow("h2")]

        let first = try store.ingest(highlights: rows)
        XCTAssertEqual(first.newHighlights, 2)
        XCTAssertEqual(first.changedVolumeIds, ["vol-1"])

        // Second run with the same rows: nothing new, nothing changed.
        let second = try store.ingest(highlights: rows)
        XCTAssertEqual(second.newHighlights, 0)
        XCTAssertTrue(second.changedVolumeIds.isEmpty)

        // A third run with one extra row: only the delta counts.
        let third = try store.ingest(highlights: rows + [highlightRow("h3")])
        XCTAssertEqual(third.newHighlights, 1)
        XCTAssertEqual(third.changedVolumeIds, ["vol-1"])
    }

    func testIngestDeduplicatesWords() throws {
        let rows = [
            KoboWordRow(word: "halcyon", volumeId: "vol-1",
                        dateCreated: nil, bookTitle: "Test Book"),
        ]
        XCTAssertEqual(try store.ingest(words: rows), ["halcyon"])
        XCTAssertEqual(try store.ingest(words: rows), [])
    }

    func testBooksAndHighlightsRoundTrip() throws {
        _ = try store.ingest(highlights: [highlightRow("h1"), highlightRow("h2")])

        let books = try store.fetchBooks()
        XCTAssertEqual(books.count, 1)
        XCTAssertEqual(books[0].title, "Test Book")
        XCTAssertEqual(books[0].highlightCount, 2)

        let highlights = try store.fetchHighlights(volumeId: "vol-1")
        XCTAssertEqual(highlights.count, 2)
        XCTAssertEqual(highlights[0].text, "Some passage.")
        XCTAssertEqual(highlights[0].location, "30%")
    }

    func testAnkiBookkeeping() throws {
        _ = try store.ingest(words: [
            KoboWordRow(word: "laconic", volumeId: nil, dateCreated: nil, bookTitle: nil),
            KoboWordRow(word: "obdurate", volumeId: nil, dateCreated: nil, bookTitle: nil),
        ])
        XCTAssertEqual(try store.wordsPendingAnki().count, 2)

        try store.markInAnki(["laconic"])
        let pending = try store.wordsPendingAnki()
        XCTAssertEqual(pending.map(\.word), ["obdurate"])

        try store.saveDefinition("(adj) using few words", for: "laconic")
        let laconic = try store.fetchWords().first { $0.word == "laconic" }
        XCTAssertEqual(laconic?.definition, "(adj) using few words")
        XCTAssertTrue(laconic?.inAnki == true)
    }

    func testSyncRunHistory() throws {
        var outcome = SyncOutcome(trigger: .deviceConnected)
        outcome.highlightsAdded = 3
        outcome.wordsAdded = 2
        outcome.notesWritten = 1
        outcome.errors = ["Anki unreachable"]
        try store.record(outcome)

        let runs = try store.fetchRuns()
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].trigger, .deviceConnected)
        XCTAssertEqual(runs[0].highlightsAdded, 3)
        XCTAssertEqual(runs[0].error, "Anki unreachable")
    }

    func testCSVEscaping() {
        XCTAssertEqual(AnkiExporter.csvEscape("plain"), "plain")
        XCTAssertEqual(AnkiExporter.csvEscape("a,b"), "\"a,b\"")
        XCTAssertEqual(AnkiExporter.csvEscape("say \"hi\""), "\"say \"\"hi\"\"\"")
    }
}
