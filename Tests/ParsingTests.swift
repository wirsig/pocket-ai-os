import XCTest
@testable import PocketAI

@MainActor
final class ParsingTests: XCTestCase {
    func testThinkSplit() {
        XCTAssertEqual(ReplyParser.split("a</think>b", think: true).answer, "b")
        XCTAssertEqual(ReplyParser.split("unfertig", think: true).answer, "")
        XCTAssertEqual(ReplyParser.split("direkt", think: false).answer, "direkt")
    }

    func testSandbox() {
        XCTAssertThrowsError(try AgentTools.url("../geheim"))
        XCTAssertNoThrow(try AgentTools.url("ordner/datei.txt"))
    }
}
