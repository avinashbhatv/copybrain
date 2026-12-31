import XCTest
@testable import CopyBrain

final class TemplateExpanderTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!
    private var now: Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = utc
        return cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 14, minute: 5))!
    }
    private func ex(_ s: String, clip: String? = "CLIP") -> String {
        TemplateExpander.expand(s, now: now, clipboard: clip, uuid: { UUID(uuidString: "11111111-2222-3333-4444-555555555555")! }, timeZone: utc)
    }

    func testDateTimeVariables() {
        XCTAssertEqual(ex("{{date}}"), "2026-12-31")
        XCTAssertEqual(ex("{{time}}"), "14:05")
        XCTAssertEqual(ex("{{datetime}}"), "2026-12-31 14:05")
        XCTAssertEqual(ex("{{weekday}}"), "Thursday")
        XCTAssertEqual(ex("{{date:dd MMM yyyy}}"), "31 Dec 2026")
    }
    func testClipboardAndUUID() {
        XCTAssertEqual(ex("[{{clipboard}}]"), "[CLIP]")
        XCTAssertEqual(ex("[{{clipboard}}]", clip: nil), "[]")
        XCTAssertEqual(ex("{{uuid}}"), "11111111-2222-3333-4444-555555555555")
    }
    func testUnknownAndEscaped() {
        XCTAssertEqual(ex("{{nope}} {{date}}"), "{{nope}} 2026-12-31")
        XCTAssertEqual(ex("\\{{date}}"), "{{date}}")
        XCTAssertEqual(ex("plain"), "plain")
    }
}

final class SharePackTests: XCTestCase {
    func testMappingMergeKeepsExistingKeys() {
        let m = SharePack.mergeMappings(existingText: "mail=a@b.com\n",
                                        incoming: [.init(key: "MAIL", value: "x"), .init(key: "new", value: "v"), .init(key: "bad=key", value: "x")])
        XCTAssertEqual(m.added, 1)
        XCTAssertEqual(m.skipped, 2)
        XCTAssertEqual(TextMappings(text: m.text).entries.first { $0.key == "mail" }?.value, "a@b.com")
    }
    func testSnippetMergeRenamesClashes() {
        let s = SharePack.mergeSnippets(existing: [("deploy", "kubectl apply")],
                                        incoming: [.init(name: "deploy", content: "kubectl apply"), .init(name: "Deploy", content: "helm upgrade")])
        XCTAssertEqual(s.skipped, 1)
        XCTAssertEqual(s.toAdd.map(\.name), ["Deploy (imported)"])
    }
    func testSensitiveExcludedByDefaultAndRoundTrip() throws {
        let pack = SharePack.make(mappings: [], snippets: [("a", "1", false), ("secret", "2", true)], includeSensitive: false)
        XCTAssertEqual(pack.snippets.map(\.name), ["a"])
        XCTAssertEqual(try SharePack.decode(pack.encoded()).snippets, pack.snippets)
        XCTAssertThrowsError(try SharePack.decode(Data("{\"a\":1}".utf8)))
    }
}
