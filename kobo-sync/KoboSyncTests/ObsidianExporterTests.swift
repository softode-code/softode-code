import XCTest
@testable import KoboSync

final class ObsidianExporterTests: XCTestCase {

    private var vault: URL!

    override func setUpWithError() throws {
        vault = FileManager.default.temporaryDirectory
            .appendingPathComponent("KoboSyncTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: vault)
    }

    private func makeExporter() -> ObsidianExporter {
        ObsidianExporter(vaultURL: vault, subfolder: "Kobo Highlights",
                         template: DefaultTemplate.text)
    }

    private let book = Book(volumeId: "vol-1", title: "Deep Work", author: "Cal Newport",
                            highlightCount: 1, lastHighlightDate: nil)

    private func highlight(_ id: String, _ text: String, note: String? = nil) -> Highlight {
        Highlight(bookmarkId: id, volumeId: "vol-1", text: text, note: note,
                  chapterProgress: 0.5, color: 0, dateCreated: Date())
    }

    func testCreatesNoteWithFrontmatterAndHighlights() throws {
        let url = try makeExporter().export(
            book: book, highlights: [highlight("h1", "Clarity about what matters.")])
        let content = try String(contentsOf: url, encoding: .utf8)

        XCTAssertTrue(content.hasPrefix("---\n"))
        XCTAssertTrue(content.contains("title: \"Deep Work\""))
        XCTAssertTrue(content.contains("> Clarity about what matters."))
        XCTAssertTrue(content.contains(ObsidianExporter.startMarker))
        XCTAssertTrue(content.contains(ObsidianExporter.endMarker))
    }

    func testUserProseSurvivesResync() throws {
        let exporter = makeExporter()
        let url = try exporter.export(
            book: book, highlights: [highlight("h1", "First highlight.")])

        // Reader adds their own thoughts outside the managed region.
        var content = try String(contentsOf: url, encoding: .utf8)
        content += "\n## My take\nThis one changed my mornings.\n"
        try content.write(to: url, atomically: true, encoding: .utf8)

        // A later sync adds a highlight and rebuilds the managed region.
        _ = try exporter.export(book: book, highlights: [
            highlight("h1", "First highlight."),
            highlight("h2", "Second highlight.", note: "so true"),
        ])

        let merged = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(merged.contains("## My take"))
        XCTAssertTrue(merged.contains("changed my mornings"))
        XCTAssertTrue(merged.contains("Second highlight."))
        XCTAssertTrue(merged.contains("**Note:** so true"))
        XCTAssertEqual(merged.components(separatedBy: ObsidianExporter.startMarker).count, 2)
    }

    func testExportIsIdempotent() throws {
        let exporter = makeExporter()
        let highlights = [highlight("h1", "Same highlight.")]
        let url = try exporter.export(book: book, highlights: highlights)
        let first = try String(contentsOf: url, encoding: .utf8)
        _ = try exporter.export(book: book, highlights: highlights)
        let second = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(first, second)
    }

    func testMergeAppendsWhenExistingFileHasNoMarkers() {
        let rendered = "\(ObsidianExporter.startMarker)\n> quote\n\(ObsidianExporter.endMarker)"
        let merged = ObsidianExporter.merge(existing: "My own note.\n", rendered: rendered)
        XCTAssertTrue(merged.hasPrefix("My own note."))
        XCTAssertTrue(merged.contains("> quote"))
    }

    func testFileNameSanitization() {
        let tricky = Book(volumeId: "v", title: "What If?: Serious/Silly \"Answers\" #1",
                          author: nil, highlightCount: 0, lastHighlightDate: nil)
        let name = ObsidianExporter.fileName(for: tricky)
        XCTAssertFalse(name.contains("/"))
        XCTAssertFalse(name.contains(":"))
        XCTAssertFalse(name.contains("\""))
        XCTAssertFalse(name.contains("#"))
        XCTAssertTrue(name.hasSuffix(".md"))
    }

    func testYamlTitleQuotesEscaped() throws {
        let quoted = Book(volumeId: "v2", title: "The \"Best\" Book", author: nil,
                          highlightCount: 1, lastHighlightDate: nil)
        let url = try makeExporter().export(
            book: quoted,
            highlights: [Highlight(bookmarkId: "h", volumeId: "v2", text: "x", note: nil,
                                   chapterProgress: nil, color: 0, dateCreated: nil)])
        let content = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(content.contains("title: \"The \\\"Best\\\" Book\""))
    }
}
