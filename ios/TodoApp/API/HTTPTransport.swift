import Foundation

/// サーバーから受け取った Cookie。削除の指示（値が空・期限切れ）なら `deleted` が true
nonisolated struct ResponseCookie: Equatable {
    let name: String
    let value: String
    var deleted = false
}

/// サーバーからの応答（`HTTPTransport` が返す生の内容）
nonisolated struct RawResponse {
    let status: Int
    let body: Data
    var cookies: [ResponseCookie] = []
}

/// HTTP の送受信。テストでは偽物（FakeServer）に差し替える。
protocol HTTPTransport: AnyObject {
    func send(method: String, url: URL, headers: [String: String], cookies: [String: String], body: Data?) async throws
        -> RawResponse
}

/// URLSession による送受信。
/// Cookie は ApiClient が自分で管理するので、URLSession には保存も自動送信もさせない。
final class URLSessionTransport: HTTPTransport {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration: config)
    }

    func send(method: String, url: URL, headers: [String: String], cookies: [String: String], body: Data?) async throws
        -> RawResponse
    {
        var request = URLRequest(url: url)
        request.httpMethod = method
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        if !cookies.isEmpty {
            let header = cookies.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
            request.setValue(header, forHTTPHeaderField: "Cookie")
        }
        if let body {
            // Content-Type は ApiClient が headers に入れる（JSON か、画像の multipart か）
            request.httpBody = body
            // 画像の送信は時間がかかることがある
            if body.count > 100_000 { request.timeoutInterval = 60 }
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        var fields: [String: String] = [:]
        for (key, value) in http.allHeaderFields {
            if let key = key as? String, let value = value as? String {
                fields[key] = value
            }
        }
        let now = Date()
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: fields, for: url).map { cookie in
            let expired = cookie.expiresDate.map { $0 <= now } ?? false
            return ResponseCookie(name: cookie.name, value: cookie.value, deleted: expired || cookie.value.isEmpty)
        }
        return RawResponse(status: http.statusCode, body: data, cookies: cookies)
    }
}
