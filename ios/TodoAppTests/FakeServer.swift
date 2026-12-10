import Foundation

@testable import TodoApp

/// Spring Boot の動き（セッション Cookie・CSRF・401）をまねる偽のサーバー（Flutter 版の test/fake_server.dart と同じ）
final class FakeServer: HTTPTransport {
    var passwords = ["taro@example.com": "password1"]
    var todos: [[String: Any]] = []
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
        let json = body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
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
            return respond(200, Array(todos.reversed()))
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
            return respond(201, todo)
        default:
            break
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
            return respond(200, todos[index])
        case "DELETE":
            todos.remove(at: index)
            return respond(204)
        default:
            return respond(404)
        }
    }
}
