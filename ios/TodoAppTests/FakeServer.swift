import Foundation

@testable import TodoApp

/// Spring Boot の動き（セッション Cookie・CSRF・401）をまねる偽のサーバー（Flutter 版の test/fake_server.dart と同じ）
final class FakeServer: HTTPTransport {
    var passwords = ["taro@example.com": "password1"]
    var todos: [[String: Any]] = []
    /// 添付画像（画像 ID → (TODO の ID, 中身)）
    var images: [Int: (todoId: Int, data: Data)] = [:]
    /// 最後に受け取った multipart のファイル名・Content-Type
    var lastUpload: (filename: String, contentType: String)?
    private var nextImageId = 1
    var log: [String] = []

    /// 新規登録で「メールで送った」確認コード（メールアドレス → コード）
    var sentCodes: [String: String] = [:]
    var reachable = true

    private var session: String?
    private var sessionEmail: String?
    private var counter = 0
    private var csrf = "csrf-0"

    /// セッションの有効期限切れをまねる
    func expireSession() {
        session = nil
    }

    func send(method: String, url: URL, headers: [String: String], cookies: [String: String], body: Data?) async throws
        -> RawResponse
    {
        if !reachable { throw URLError(.cannotConnectToHost) }
        let path = url.path
        log.append("\(method) \(path)")
        let signedIn = session != nil && cookies["JSESSIONID"] == session
        let isJSON = headers["Content-Type"] == "application/json"
        let json = isJSON ? body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:] : [:]
        var setCookies: [ResponseCookie] = []
        func respond(_ status: Int, _ data: Any? = nil) -> RawResponse {
            let bytes = data.flatMap { try? JSONSerialization.data(withJSONObject: $0) } ?? Data()
            return RawResponse(status: status, body: bytes, cookies: setCookies)
        }
        func startSession(_ email: String) {
            counter += 1
            session = "session-\(counter)"
            sessionEmail = email
            csrf = "csrf-\(counter)"
            setCookies = [
                ResponseCookie(name: "JSESSIONID", value: session!),
                ResponseCookie(name: "XSRF-TOKEN", value: "", deleted: true),
            ]
        }

        // CSRF トークンが無い・違うときは発行する
        if cookies["XSRF-TOKEN"] != csrf {
            setCookies.append(ResponseCookie(name: "XSRF-TOKEN", value: csrf))
        }
        if method != "GET" && headers["X-XSRF-TOKEN"] != csrf {
            return respond(403)
        }

        switch (method, path) {
        case ("GET", "/api/auth/me"):
            return signedIn ? respond(200, ["id": 1, "email": sessionEmail!]) : respond(204)
        case ("POST", "/api/auth/login"):
            let email = json["email"] as! String
            guard passwords[email] == json["password"] as? String else {
                return respond(401, ["errors": ["メールアドレスまたはパスワードが正しくありません"]])
            }
            startSession(email)
            return respond(200, ["id": 1, "email": email])
        case ("POST", "/api/auth/register"):
            sentCodes[json["email"] as! String] = String("0\(123456 + sentCodes.count)".prefix(6))
            return respond(202, ["message": "確認コードをメールで送信しました。"])
        case ("POST", "/api/auth/activate"):
            let email = json["email"] as! String
            guard sentCodes[email] == json["code"] as? String else {
                return respond(400, ["errors": ["確認コードが正しくないか、有効期限が切れています。"]])
            }
            sentCodes[email] = nil
            passwords[email] = json["password"] as? String
            startSession(email)
            return respond(200, ["id": 2, "email": email])
        case ("POST", "/api/auth/logout"):
            session = nil
            return respond(204)
        default:
            break
        }
        guard signedIn else { return respond(401) }
        switch (method, path) {
        case ("GET", "/api/todos"):
            return respond(200, todos.reversed().map(withImages))
        case ("POST", "/api/todos"):
            let todo: [String: Any] = [
                "id": todos.count + 1,
                "title": json["title"]!,
                "description": json["description"] ?? NSNull(),
                "completed": json["completed"] ?? false,
                "createdAt": "2026-12-09T10:00:00",
                "updatedAt": "2026-12-09T10:00:00",
            ]
            todos.append(todo)
            return respond(201, withImages(todo))
        default:
            break
        }
        // /api/todos/{id}/images[/{imageId}]
        let parts = path.split(separator: "/").map(String.init)
        if parts.count >= 4, parts[3] == "images", let todoId = Int(parts[2]) {
            guard todos.contains(where: { $0["id"] as? Int == todoId }) else { return respond(404) }
            switch (method, parts.count) {
            case ("POST", 4):
                guard let body, let file = Self.filePart(body, contentType: headers["Content-Type"] ?? "") else {
                    return respond(400, ["errors": ["画像が送信されていません"]])
                }
                guard images.values.filter({ $0.todoId == todoId }).count < 3 else {
                    return respond(400, ["errors": ["画像は 1 つの TODO に 3 枚まで添付できます"]])
                }
                lastUpload = (file.filename, file.contentType)
                let id = nextImageId
                nextImageId += 1
                images[id] = (todoId, file.data)
                return respond(201, ["id": id])
            case ("GET", 5):
                guard let id = Int(parts[4]), let image = images[id], image.todoId == todoId else { return respond(404) }
                return RawResponse(status: 200, body: image.data, cookies: setCookies)
            case ("DELETE", 5):
                guard let id = Int(parts[4]), images[id]?.todoId == todoId else { return respond(404) }
                images[id] = nil
                return respond(204)
            default:
                return respond(404)
            }
        }
        // /api/todos/{id} の更新・削除
        guard path.hasPrefix("/api/todos/"), let id = Int(path.dropFirst("/api/todos/".count)),
            let index = todos.firstIndex(where: { $0["id"] as? Int == id })
        else { return respond(404) }
        switch method {
        case "PUT":
            todos[index]["title"] = json["title"]!
            todos[index]["description"] = json["description"] ?? NSNull()
            todos[index]["completed"] = json["completed"] ?? false
            todos[index]["updatedAt"] = "2026-12-09T11:00:00"
            return respond(200, withImages(todos[index]))
        case "DELETE":
            todos.remove(at: index)
            images = images.filter { $0.value.todoId != id }
            return respond(204)
        default:
            return respond(404)
        }
    }

    private func withImages(_ todo: [String: Any]) -> [String: Any] {
        var todo = todo
        let id = todo["id"] as? Int
        todo["imageIds"] = images.filter { $0.value.todoId == id }.keys.sorted()
        return todo
    }

    /// multipart/form-data から "file" のパートを取り出す
    static func filePart(_ body: Data, contentType: String) -> (filename: String, contentType: String, data: Data)? {
        guard contentType.hasPrefix("multipart/form-data; boundary="),
            let boundary = contentType.components(separatedBy: "boundary=").last
        else { return nil }
        let delimiter = Data("--\(boundary)".utf8)
        guard let start = body.range(of: delimiter),
            let headerEnd = body.range(of: Data("\r\n\r\n".utf8), in: start.upperBound..<body.endIndex),
            let end = body.range(of: Data("\r\n--\(boundary)--".utf8), in: headerEnd.upperBound..<body.endIndex),
            let header = String(data: body[start.upperBound..<headerEnd.lowerBound], encoding: .utf8),
            header.contains("name=\"file\"")
        else { return nil }
        let filename = header.components(separatedBy: "filename=\"").last?.components(separatedBy: "\"").first ?? ""
        let type = header.components(separatedBy: "Content-Type: ").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (filename, type, Data(body[headerEnd.upperBound..<end.lowerBound]))
    }
}
