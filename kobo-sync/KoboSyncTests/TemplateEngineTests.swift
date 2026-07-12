import XCTest
@testable import KoboSync

final class TemplateEngineTests: XCTestCase {

    func testVariableSubstitution() {
        XCTAssertEqual(
            TemplateEngine.render("Hello {{name}}!", context: ["name": "Umer"]),
            "Hello Umer!")
    }

    func testDotPathLookup() {
        let context: [String: Any] = ["book": ["title": "Deep Work"] as [String: Any]]
        XCTAssertEqual(
            TemplateEngine.render("{{book.title}}", context: context),
            "Deep Work")
    }

    func testMissingVariableRendersEmpty() {
        XCTAssertEqual(TemplateEngine.render("[{{missing}}]", context: [:]), "[]")
    }

    func testNoHTMLEscaping() {
        XCTAssertEqual(
            TemplateEngine.render("{{q}}", context: ["q": "\"Fish & Chips\" <yum>"]),
            "\"Fish & Chips\" <yum>")
    }

    func testArraySectionIterates() {
        let context: [String: Any] = [
            "items": [["n": "a"], ["n": "b"]] as [[String: Any]],
        ]
        XCTAssertEqual(
            TemplateEngine.render("{{#items}}({{n}}){{/items}}", context: context),
            "(a)(b)")
    }

    func testTruthySectionRendersOnce() {
        XCTAssertEqual(
            TemplateEngine.render("{{#note}}note: {{note}}{{/note}}",
                                  context: ["note": "hello"]),
            "note: hello")
        XCTAssertEqual(
            TemplateEngine.render("{{#note}}never{{/note}}", context: [:]),
            "")
        XCTAssertEqual(
            TemplateEngine.render("{{#note}}never{{/note}}", context: ["note": ""]),
            "")
    }

    func testInvertedSection() {
        XCTAssertEqual(
            TemplateEngine.render("{{^items}}empty{{/items}}",
                                  context: ["items": [] as [Any]]),
            "empty")
        XCTAssertEqual(
            TemplateEngine.render("{{^items}}empty{{/items}}",
                                  context: ["items": [["a": 1]] as [[String: Any]]]),
            "")
    }

    func testCommentDropped() {
        XCTAssertEqual(
            TemplateEngine.render("a{{! ignore me }}b", context: [:]),
            "ab")
    }

    func testNewlineRunsCollapsed() {
        XCTAssertEqual(
            TemplateEngine.render("a\n\n\n\nb", context: [:]),
            "a\n\nb")
    }

    func testMalformedTemplateValidation() {
        XCTAssertThrowsError(try TemplateEngine.validate("{{#open}}never closed"))
        XCTAssertThrowsError(try TemplateEngine.validate("{{/stray}}"))
        XCTAssertNoThrow(try TemplateEngine.validate(DefaultTemplate.text))
    }

    func testScopeStackFallsThroughToOuter() {
        let context: [String: Any] = [
            "outer": "O",
            "items": [["inner": "I"]] as [[String: Any]],
        ]
        XCTAssertEqual(
            TemplateEngine.render("{{#items}}{{inner}}{{outer}}{{/items}}",
                                  context: context),
            "IO")
    }
}
