@testable import penteLive
import XCTest

final class TbNoteTests: XCTestCase {
    func testHasNote() {
        XCTAssertFalse(TbNotes.hasNote(nil))
        XCTAssertFalse(TbNotes.hasNote(""))
        XCTAssertFalse(TbNotes.hasNote("  \n\t "))
        XCTAssertTrue(TbNotes.hasNote("a"))
        XCTAssertTrue(TbNotes.hasNote("  a  "))
    }

    func d(_ s: String) -> Data {
        Data(s.utf8)
    }

    func testParseNote() {
        XCTAssertEqual(TbNotes.parse(d(#"{"note":"plan: f4","canEdit":true,"updated":1732790000123}"#), status: 200),
                       .note(TbNote(note: "plan: f4", canEdit: true, updated: 1_732_790_000_123)))
    }

    func testParseNullAndMissingUpdated() {
        let expected = TbNoteReply.note(TbNote(note: "", canEdit: false, updated: nil))
        XCTAssertEqual(TbNotes.parse(d(#"{"note":"","canEdit":false,"updated":null}"#), status: 200), expected)
        XCTAssertEqual(TbNotes.parse(d(#"{"note":"","canEdit":false}"#), status: 200), expected)
    }

    func testParseConflict() {
        XCTAssertEqual(TbNotes.parse(d(#"{"error":"conflict","note":"theirs","canEdit":true,"updated":9}"#), status: 409),
                       .conflict(TbNote(note: "theirs", canEdit: true, updated: 9)))
    }

    func testParseErrors() {
        let cases: [(Int, String)] = [(403, "subscribers_only"), (400, "too_long"), (400, "bad_request"),
                                      (404, "not_found"), (403, "not_player")]
        for (status, code) in cases {
            XCTAssertEqual(TbNotes.parse(d(#"{"error":"\#(code)"}"#), status: status), .error(code))
        }
    }

    func testParseInvalidReplies() {
        let cases: [(Data?, Int?)] = [
            (nil, 200),
            (d("<html>login</html>"), 200),
            (d("<html>404</html>"), 404),
            (d("{}"), 200),
            (d(#"{"note":1,"canEdit":true}"#), 200),
            (d(#"{"error":"x"}"#), 200),
            (d(#"{"error":"conflict"}"#), 409),
            (d(#"{"note":"a","canEdit":true}"#), nil),
            (d("[]"), 403),
        ]
        for (data, status) in cases {
            XCTAssertEqual(TbNotes.parse(data, status: status), .invalid, "status \(String(describing: status))")
        }
    }

    func testMode() {
        XCTAssertEqual(TbNotes.mode(for: TbNote(note: "", canEdit: true, updated: nil)), .edit)
        XCTAssertEqual(TbNotes.mode(for: TbNote(note: "x", canEdit: true, updated: nil)), .edit)
        XCTAssertEqual(TbNotes.mode(for: TbNote(note: "x", canEdit: false, updated: nil)), .readOnly)
        XCTAssertEqual(TbNotes.mode(for: TbNote(note: "", canEdit: false, updated: nil)), .subscribeOnly)
    }

    func testLengthCountsUTF16() {
        XCTAssertEqual(TbNotes.length("abc"), 3)
        XCTAssertEqual(TbNotes.length("😀"), 2)
        XCTAssertFalse(TbNotes.isTooLong(String(repeating: "a", count: 2000)))
        XCTAssertTrue(TbNotes.isTooLong(String(repeating: "a", count: 2001)))
        XCTAssertFalse(TbNotes.isTooLong(String(repeating: "😀", count: 1000)))
        XCTAssertTrue(TbNotes.isTooLong(String(repeating: "😀", count: 1001)))
    }

    func testUpdatedParam() {
        XCTAssertEqual(TbNotes.updatedParam(nil), "")
        XCTAssertEqual(TbNotes.updatedParam(1_732_790_000_123), "1732790000123")
    }

    func testGetRequest() throws {
        let r = TbNoteService.getRequest(gid: "50000000001234")
        XCTAssertEqual(r.httpMethod, "GET")
        XCTAssertEqual(r.url?.path, "/gameServer/tb/note")
        let items = try URLComponents(url: XCTUnwrap(r.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "gid" }?.value, "50000000001234")
        XCTAssertNotNil(items.first { $0.name == "name2" })
        XCTAssertNotNil(items.first { $0.name == "password2" })
        XCTAssertEqual(r.cachePolicy, .reloadIgnoringLocalCacheData)
        XCTAssertEqual(r.timeoutInterval, 7.0)
    }

    func testPostRequestEncodesNote() {
        func items(_ r: URLRequest) -> [String: String] {
            var c = URLComponents()
            c.percentEncodedQuery = String(data: r.httpBody ?? Data(), encoding: .utf8)
            var out: [String: String] = [:]
            for i in c.queryItems ?? [] {
                out[i.name] = i.value ?? ""
            }
            return out
        }
        let r = TbNoteService.postRequest(gid: "12", note: "a&b=c ü😀\n+", updated: 1_732_790_000_123)
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        let p = items(r)
        XCTAssertEqual(p["note"], "a&b=c ü😀\n+")
        XCTAssertEqual(p["gid"], "12")
        XCTAssertEqual(p["updated"], "1732790000123")
        XCTAssertEqual(items(TbNoteService.postRequest(gid: "12", note: "x", updated: nil))["updated"], "")
    }
}
