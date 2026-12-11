@testable import penteLive
import XCTest

final class PenteErrorsTests: XCTestCase {
    func testOfflineMessage() {
        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        XCTAssertEqual(PenteErrors.message(for: error),
                       "No internet connection. Check your connection and try again.")
        XCTAssertTrue(PenteErrors.wasCertainlyNotSent(error))
    }

    func testTimeoutMessage() {
        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)
        XCTAssertEqual(PenteErrors.message(for: error), "pente.org took too long to answer. Please try again.")
        XCTAssertFalse(PenteErrors.wasCertainlyNotSent(error))
    }

    func testOutcomeUnknownErrorsAreNotRetryable() {
        // The server may have the request: never offer a blind Retry.
        XCTAssertFalse(PenteErrors.wasCertainlyNotSent(NSError(domain: NSURLErrorDomain, code: NSURLErrorNetworkConnectionLost)))
        XCTAssertFalse(PenteErrors.wasCertainlyNotSent(NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)))
        XCTAssertFalse(PenteErrors.wasCertainlyNotSent(nil))
        // An HTTP status error from PenteHTTPClient is a server answer.
        XCTAssertFalse(PenteErrors.wasCertainlyNotSent(NSError(domain: "com.alamofire.error.serialization.response",
                                                               code: NSURLErrorBadServerResponse)))
    }

    func testCertainlyNotSentErrors() {
        for code in [NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed,
                     NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff, NSURLErrorSecureConnectionFailed]
        {
            XCTAssertTrue(PenteErrors.wasCertainlyNotSent(NSError(domain: NSURLErrorDomain, code: code)), "\(code)")
        }
    }

    func testHTTPStatusError() throws {
        let url = try XCTUnwrap(URL(string: "https://www.pente.org/gameServer/tb/move"))
        let response = HTTPURLResponse(url: url, statusCode: 409, httpVersion: nil, headerFields: nil)
        let statusError = NSError(domain: "com.alamofire.error.serialization.response", code: NSURLErrorBadServerResponse)
        XCTAssertTrue(PenteErrors.isHTTPStatusError(statusError, response: response))
        XCTAssertFalse(PenteErrors.isHTTPStatusError(NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut), response: response))
        XCTAssertFalse(PenteErrors.isHTTPStatusError(statusError, response: nil))
        XCTAssertFalse(PenteErrors.isHTTPStatusError(nil, response: response))
    }

    func testOtherURLErrorMessage() {
        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost)
        XCTAssertEqual(PenteErrors.message(for: error), "Can't reach pente.org right now. Please try again in a bit.")
    }

    func testNonURLErrorMessage() {
        XCTAssertEqual(PenteErrors.message(for: NSError(domain: "x", code: 1)),
                       "Something went wrong. Please try again.")
        XCTAssertEqual(PenteErrors.message(for: nil), "Something went wrong. Please try again.")
    }

    func testMobileSuccessByRedirect() {
        let url = URL(string: "https://www.pente.org/gameServer/mobile/empty.jsp")
        XCTAssertTrue(PenteErrors.isMobileSuccess(body: "<html></html>", url: url))
    }

    func testMobileSuccessByEmptyBody() {
        let url = URL(string: "https://www.pente.org/gameServer/tb/newGame")
        XCTAssertTrue(PenteErrors.isMobileSuccess(body: " \n", url: url))
        XCTAssertTrue(PenteErrors.isMobileSuccess(body: nil, url: url))
    }

    func testMobileFailureByHTML() {
        let url = URL(string: "https://www.pente.org/gameServer/tb/newGame")
        XCTAssertFalse(PenteErrors.isMobileSuccess(body: "<html>Creating set failed: x</html>", url: url))
    }

    func testTbMoveAcceptedByRedirectToEmptyPage() {
        let url = URL(string: "https://www.pente.org/gameServer/mobile/empty.jsp")
        XCTAssertNil(PenteErrors.tbMoveRefusal(body: "", url: url))
    }

    func testTbMoveRefusedWithServerReason() {
        // MoveServlet.handleError forwards to tb/error.jsp: HTTP 200, full page.
        let url = URL(string: "https://www.pente.org/gameServer/tb/game?command=move&mobile=&gid=1&moves=5")
        let html = "<html><head><title>Pente.org » error\n</title></head><body><div class=\"pagebody\">"
            + "<td valign=\"top\" width=\"100%\">\n\nError: Invalid game, game not active.\n\n<br>\n\n</td>"
            + "</div></body></html>"
        XCTAssertEqual(PenteErrors.tbMoveRefusal(body: html, url: url), "Invalid game, game not active.")
    }

    func testTbMoveRefusedWithoutReason() {
        // e.g. an expired session answered with the login page.
        let url = URL(string: "https://www.pente.org/gameServer/login.jsp")
        XCTAssertEqual(PenteErrors.tbMoveRefusal(body: "<html>login</html>", url: url),
                       "pente.org could not accept this move. Reload the game and try again.")
    }

    func testServerFailureText() {
        let html = "<b><font color=\"#8b0000\">\n            Creating set failed: Player is ignoring your invitations.\n         </font></b>"
        XCTAssertEqual(PenteErrors.serverFailureText(in: html, prefix: "Creating set failed:"),
                       "Player is ignoring your invitations.")
    }

    func testServerFailureTextMissing() {
        XCTAssertNil(PenteErrors.serverFailureText(in: "<html>login</html>", prefix: "Creating set failed:"))
        XCTAssertNil(PenteErrors.serverFailureText(in: nil, prefix: "Creating set failed:"))
        XCTAssertNil(PenteErrors.serverFailureText(in: "Creating set failed: <b>", prefix: "Creating set failed:"))
    }
}
