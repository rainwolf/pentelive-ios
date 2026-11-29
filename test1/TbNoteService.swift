import Foundation

/// Network access for `/gameServer/tb/note`. Completions run on the main queue
/// (PenteHTTPClient guarantees it).
enum TbNoteService {
    private static let timeout: TimeInterval = 7.0

    private static var url: URL {
        URL(string: (developmentEnabled() ? "https://localhost" : "https://www.pente.org") + "/gameServer/tb/note")!
    }

    private static func credentials() -> [(String, String)] {
        let defaults = UserDefaults.standard
        return [("name2", defaults.string(forKey: "username") ?? ""),
                ("password2", defaults.string(forKey: "password") ?? "")]
    }

    static func getRequest(gid: String) -> URLRequest {
        let query = BlockedPlayers.formEncode([("gid", gid)] + credentials())
        var request = URLRequest(url: URL(string: url.absoluteString + "?" + query)!)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return request
    }

    static func postRequest(gid: String, note: String, updated: Int64?) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let params = [("gid", gid), ("note", note), ("updated", TbNotes.updatedParam(updated))] + credentials()
        request.httpBody = Data(BlockedPlayers.formEncode(params).utf8)
        return request
    }

    private static func send(_ request: URLRequest, _ completion: @escaping (TbNoteReply) -> Void) {
        PenteHTTPClient.send(request) { data, response, _ in
            completion(TbNotes.parse(data, status: (response as? HTTPURLResponse)?.statusCode))
        }
    }

    static func load(gid: String, _ completion: @escaping (TbNoteReply) -> Void) {
        send(getRequest(gid: gid), completion)
    }

    static func save(gid: String, note: String, updated: Int64?, _ completion: @escaping (TbNoteReply) -> Void) {
        send(postRequest(gid: gid, note: note, updated: updated), completion)
    }
}
