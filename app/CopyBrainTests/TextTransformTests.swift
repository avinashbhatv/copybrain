import XCTest
@testable import CopyBrain

final class TextTransformTests: XCTestCase {
    func testCaseConversions() {
        XCTAssertEqual(TextTransform.snakeCase.apply("helloWorld fooBar"), "hello_world_foo_bar")
        XCTAssertEqual(TextTransform.camelCase.apply("hello_world-foo"), "helloWorldFoo")
        XCTAssertEqual(TextTransform.kebabCase.apply("HelloWorld"), "hello-world")
        XCTAssertEqual(TextTransform.upperSnakeCase.apply("some value"), "SOME_VALUE")
    }

    func testJSON() {
        XCTAssertEqual(TextTransform.jsonMinify.apply("{ \"a\" : 1 }"), "{\"a\":1}")
        XCTAssertNotNil(TextTransform.jsonPretty.apply("{\"a\":1}"))
        XCTAssertNil(TextTransform.jsonPretty.apply("not json"))
    }

    func testEncoding() {
        XCTAssertEqual(TextTransform.base64Encode.apply("hi"), "aGk=")
        XCTAssertEqual(TextTransform.base64Decode.apply("aGk="), "hi")
        XCTAssertEqual(TextTransform.urlEncode.apply("a b&c"), "a%20b%26c")
        XCTAssertEqual(TextTransform.urlDecode.apply("a%20b%26c"), "a b&c")
    }

    func testLines() {
        XCTAssertEqual(TextTransform.sortUniqueLines.apply("b\na\nb"), "a\nb")
        XCTAssertEqual(TextTransform.uniqueLines.apply("b\na\nb"), "b\na")
        XCTAssertNil(TextTransform.sortLines.apply("single"))
    }
}

final class TextDiffTests: XCTestCase {
    func testIdentical() {
        XCTAssertTrue(TextDiff(left: "a\nb", right: "a\nb").isIdentical)
    }

    func testChangedAddedRemoved() {
        let d = TextDiff(left: "one\ntwo\nthree", right: "one\n2\nthree\nfour")
        XCTAssertEqual(d.changedCount, 1)
        XCTAssertEqual(d.addedCount, 1)
        XCTAssertEqual(d.removedCount, 0)
        XCTAssertEqual(d.mergedText, "one\ntwo\n2\nthree\nfour")
        XCTAssertEqual(d.unifiedText, "  one\n- two\n+ 2\n  three\n+ four")
    }

    func testWordHighlight() {
        let (l, r) = TextDiff.wordSpans("host: alpha", "host: beta")
        XCTAssertTrue(l.contains(TextDiff.Span(text: "alpha", highlighted: true)))
        XCTAssertTrue(r.contains(TextDiff.Span(text: "beta", highlighted: true)))
    }
}
