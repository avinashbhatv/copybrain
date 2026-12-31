import XCTest
@testable import CopyBrain

// MARK: - String Transformations Tests

final class StringTransformationsTests: XCTestCase {

    func testBase64Encoding() {
        let input = "Hello, World!"
        let encoded = input.base64Encoded
        XCTAssertEqual(encoded, "SGVsbG8sIFdvcmxkIQ==")
    }

    func testBase64Decoding() {
        let encoded = "SGVsbG8sIFdvcmxkIQ=="
        let decoded = encoded.base64Decoded
        XCTAssertEqual(decoded, "Hello, World!")
    }

    func testBase64RoundTrip() {
        let original = "kubectl config use-context production"
        let encoded = original.base64Encoded
        let decoded = encoded.base64Decoded
        XCTAssertEqual(decoded, original)
    }

    func testJSONEscaping() {
        let input = "Hello\nWorld\t\"quoted\""
        let escaped = input.jsonEscaped
        XCTAssertTrue(escaped.contains("\\n"))
        XCTAssertTrue(escaped.contains("\\t"))
        XCTAssertTrue(escaped.contains("\\\""))
    }

    func testTrimWhitespace() {
        let input = "  \n  Hello, World!  \n  "
        let trimmed = input.trimmedWhitespace
        XCTAssertEqual(trimmed, "Hello, World!")
    }

    func testLooksLikeURL() {
        XCTAssertTrue("https://github.com".looksLikeURL)
        XCTAssertTrue("http://example.com/path?q=1".looksLikeURL)
        XCTAssertTrue("ftp://files.example.com".looksLikeURL)
        XCTAssertFalse("not a url".looksLikeURL)
        XCTAssertFalse("just some text".looksLikeURL)
    }
}
