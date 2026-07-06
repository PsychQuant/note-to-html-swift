import XCTest
import Foundation
@testable import NoteToHTML
import NoteCore

/// note-to-html task 9.3 — pipeline coverage: ZIP extraction and plist
/// parsing (through NoteParser on a synthesized .note), and the HTML
/// output structure produced by NoteConverter. (Stroke/timeline binary
/// decoding is unit-tested in note-core-swift's DecoderTests.)
final class NoteConversionPipelineTests: XCTestCase {

    private func syntheticNote() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nth-\(UUID().uuidString).note")
        try NoteFixtureGenerator.generate(at: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    // MARK: - ZIP extraction

    func testParserExtractsSynthesizedZipArchive() throws {
        let url = try syntheticNote()
        let note = try NoteParser().parse(input: url)
        XCTAssertGreaterThanOrEqual(note.pageCount, 1,
                                    "ZIP + Session.plist pipeline must yield a parsed note")
    }

    func testNonZipInputThrows() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("junk-\(UUID().uuidString).note")
        try Data("this is not a zip archive".utf8).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try NoteParser().parse(input: url),
                             "non-ZIP bytes must fail loudly, not crash or return empty")
    }

    // MARK: - plist parsing

    func testParsedPlistFieldsAreSane() throws {
        let url = try syntheticNote()
        let note = try NoteParser().parse(input: url)
        XCTAssertEqual(note.pageCount, 1, "synthetic fixture declares one page layout")
        XCTAssertTrue(note.strokes.curves.isEmpty,
                      "minimal fixture has no strokes — decode path must be empty-safe")
        XCTAssertTrue(note.timeline.isEmpty)
        XCTAssertTrue(note.recordings.isEmpty)
    }

    // MARK: - HTML output structure

    func testConvertFullProducesCompleteHTMLDocument() throws {
        let url = try syntheticNote()
        let html = try NoteConverter().convertFull(input: url)

        XCTAssertTrue(html.lowercased().contains("<!doctype html"),
                      "--full mode must emit a complete document")
        XCTAssertTrue(html.contains("<html"), "html root present")
        XCTAssertTrue(html.contains("</html>"), "document closed")
        XCTAssertTrue(html.contains("<canvas") || html.contains("canvas"),
                      "player scaffold (canvas renderer) present")
        XCTAssertFalse(html.contains("src=\"http"),
                       "self-contained output must not reference remote resources")
    }

    func testConvertFullThemesDiffer() throws {
        let url = try syntheticNote()
        let light = try NoteConverter().convertFull(input: url, theme: .light)
        let dark = try NoteConverter().convertFull(input: url, theme: .dark)
        XCTAssertNotEqual(light, dark, "theme option must affect the output document")
    }
}
