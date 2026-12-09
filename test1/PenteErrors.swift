import Foundation

/// Plain-language copy for transport errors, and the reply rules of pente.org's
/// `mobile=` form servlets (NewGameServlet, ReplyInvitationServlet).
@objc final class PenteErrors: NSObject {
    /// User-facing text for a transport error. Never shows localizedDescription.
    @objc static func message(for error: NSError?) -> String {
        guard let error, error.domain == NSURLErrorDomain else {
            return NSLocalizedString("Something went wrong. Please try again.", comment: "")
        }
        switch error.code {
        case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost,
             NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff:
            return NSLocalizedString("No internet connection. Check your connection and try again.", comment: "")
        case NSURLErrorTimedOut:
            return NSLocalizedString("pente.org took too long to answer. Please try again.", comment: "")
        default:
            return NSLocalizedString("Can't reach pente.org right now. Please try again in a bit.", comment: "")
        }
    }

    /// YES only when the request certainly never reached pente.org, so a Retry
    /// cannot double-apply it. Timeouts, dropped connections and every other
    /// error mean "outcome unknown": the server may already have applied it.
    @objc static func wasCertainlyNotSent(_ error: NSError?) -> Bool {
        guard let error, error.domain == NSURLErrorDomain else { return false }
        switch error.code {
        case NSURLErrorNotConnectedToInternet, NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost,
             NSURLErrorDNSLookupFailed, NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff,
             NSURLErrorSecureConnectionFailed:
            return true
        default:
            return false
        }
    }

    /// PenteHTTPClient reports any HTTP status outside 200-299 as an error in
    /// its own (AFNetworking-compatible) domain, with the body still delivered.
    /// That is a server answer, to be judged by status and body, not a
    /// transport failure.
    @objc static func isHTTPStatusError(_ error: NSError?, response: URLResponse?) -> Bool {
        guard let error else { return false }
        return error.domain != NSURLErrorDomain && response is HTTPURLResponse
    }

    /// Success = redirected to the 0-byte /gameServer/mobile/empty.jsp, or an empty body.
    /// Failure pages (and an expired-session login page) are non-empty HTML.
    @objc static func isMobileSuccess(body: String?, url: URL?) -> Bool {
        if let path = url?.path, path.hasSuffix("/gameServer/mobile/empty.jsp") {
            return true
        }
        return (body ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Refusal text for a turn-based move reply (MoveServlet, `mobile=`), or nil
    /// if the server took the move. MoveServlet answers a stored move with a
    /// redirect to the empty /gameServer/mobile/empty.jsp; every refusal is
    /// HTTP 200 with its error page ("Error: <reason>"), and an expired session
    /// gets the login page. The server's reason is shown as is; a page without
    /// one gets the generic text.
    @objc static func tbMoveRefusal(body: String?, url: URL?) -> String? {
        if isMobileSuccess(body: body, url: url) { return nil }
        return serverFailureText(in: body, prefix: "Error:")
            ?? NSLocalizedString("pente.org could not accept this move. Reload the game and try again.",
                                 comment: "")
    }

    /// The server's own failure text after `prefix` ("Creating set failed:",
    /// "Reply Invitation failed:"), up to the next tag, trimmed. nil if absent or empty.
    @objc static func serverFailureText(in html: String?, prefix: String) -> String? {
        guard let html, let range = html.range(of: prefix) else { return nil }
        var rest = html[range.upperBound...]
        if let tag = rest.range(of: "<") {
            rest = rest[..<tag.lowerBound]
        }
        let text = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
