import Foundation
import os

/// API 呼び出しの失敗。`status` が 0 のときはサーバーに接続できなかったことを表す。
nonisolated struct ApiError: Error, LocalizedError, Equatable {
    let status: Int

    /// 画面にそのまま表示できるメッセージ
    let message: String

    var errorDescription: String? { message }
}

/// 画面を離れたなどで処理が取り消されたか（エラーとして表示しない）
func isCancellation(_ error: Error) -> Bool {
    error is CancellationError
}

/// 画面に表示するエラーメッセージ
func errorMessage(_ error: Error) -> String {
    (error as? ApiError)?.message ?? error.localizedDescription
}

/// Spring Boot の REST API を直接呼び出すクライアント（Flutter 版の ApiClient と同じ動き）。
///
/// - サインイン状態はサーバーのセッション（JSESSIONID Cookie）で管理されるため、Cookie をメモリ上に保持して送り返す。
/// - CSRF 対策: サーバーが発行する XSRF-TOKEN Cookie の値を、POST / PUT / DELETE の X-XSRF-TOKEN ヘッダーに付ける
///   （Angular の HttpClient が自動で行っていることを自前で行う）。
/// - セッション切れ（401）のときは `onUnauthorized`（保存済みの認証情報で再サインイン）を呼び、成功したら 1 回だけやり直す。
final class ApiClient {
    private static let log = Logger(subsystem: "TodoApp", category: "api")
    private static let csrfCookie = "XSRF-TOKEN"
    private static let csrfHeader = "X-XSRF-TOKEN"

    private let transport: HTTPTransport
    private var cookies: [String: String] = [:]

    /// 401 を受け取ったときに呼ぶ。再サインインできたら true を返す。
    var onUnauthorized: (() async -> Bool)?

    /// 接続先サーバー（例: http://localhost:8080）。変えると前のサーバーの Cookie は捨てる。
    var baseURL: String? {
        didSet { cookies.removeAll() }
    }

    init(transport: HTTPTransport) {
        self.transport = transport
    }

    /// セッションと CSRF トークンを捨てる（サインアウト後など）
    func clearCookies() {
        cookies.removeAll()
    }

    // MARK: - 呼び出し

    /// 送る内容（JSON か、画像の multipart）
    private struct Payload {
        let contentType: String
        let data: Data

        static func json(_ body: (any Encodable)?) throws -> Payload? {
            try body.map { Payload(contentType: "application/json", data: try JSONEncoder().encode($0)) }
        }
    }

    /// JSON の応答を `T` に変換して返す
    func request<T: Decodable>(_ method: String, _ path: String, body: (any Encodable)? = nil) async throws -> T {
        guard let data = try await send(method, path, payload: try .json(body)) else {
            throw ApiError(status: 204, message: Self.unreadable)
        }
        return try Self.decode(data)
    }

    /// 応答が空（204 No Content）になりうる呼び出し。空なら nil
    func requestOptional<T: Decodable>(_ method: String, _ path: String, body: (any Encodable)? = nil) async throws -> T? {
        guard let data = try await send(method, path, payload: try .json(body)) else { return nil }
        return try Self.decode(data)
    }

    /// 応答の中身を使わない呼び出し
    func requestNoContent(_ method: String, _ path: String, body: (any Encodable)? = nil) async throws {
        _ = try await send(method, path, payload: try .json(body))
    }

    /// 画像などのバイナリーを GET で受け取る
    func requestData(_ path: String, accept: String = "image/*") async throws -> Data {
        guard let data = try await send("GET", path, payload: nil, accept: accept) else {
            throw ApiError(status: 204, message: Self.unreadable)
        }
        return data
    }

    /// ファイルを 1 つ multipart/form-data で POST し、JSON の応答を `T` に変換して返す
    func upload<T: Decodable>(
        _ path: String, field: String, filename: String, contentType: String, data: Data
    ) async throws -> T {
        let payload = Self.multipart(field: field, filename: filename, contentType: contentType, data: data)
        guard let body = try await send("POST", path, payload: payload) else {
            throw ApiError(status: 204, message: Self.unreadable)
        }
        return try Self.decode(body)
    }

    /// multipart/form-data の本文を作る（ファイル 1 つだけ）
    private static func multipart(field: String, filename: String, contentType: String, data: Data) -> Payload {
        let boundary = "TodoAppBoundary\(UUID().uuidString)"
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(filename)\"\r\n".utf8))
        body.append(Data("Content-Type: \(contentType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return Payload(contentType: "multipart/form-data; boundary=\(boundary)", data: body)
    }

    private func send(
        _ method: String, _ path: String, payload: Payload?, accept: String = "application/json", retry: Bool = true
    ) async throws -> Data? {
        let changesData = method != "GET"
        if changesData && cookies[Self.csrfCookie] == nil {
            try await fetchCsrfToken()
        }
        let response = try await sendRaw(method, path, payload: payload, accept: accept)

        // CSRF トークンが古い（サインイン・サインアウトで作り直された）ときは取り直して 1 回だけやり直す
        if response.status == 403 && changesData && retry {
            try await fetchCsrfToken()
            return try await send(method, path, payload: payload, accept: accept, retry: false)
        }
        // セッション切れ。/api/auth/* の 401（サインイン失敗など）は各画面で表示する
        if response.status == 401 && retry && !path.hasPrefix("/api/auth/"), let onUnauthorized {
            if await onUnauthorized() {
                return try await send(method, path, payload: payload, accept: accept, retry: false)
            }
        }
        if (200..<300).contains(response.status) {
            return response.body.isEmpty ? nil : response.body
        }
        throw ApiError(status: response.status, message: Self.errorText(response))
    }

    /// /api/auth/me を呼ぶと、サーバーが XSRF-TOKEN Cookie を発行する
    private func fetchCsrfToken() async throws {
        _ = try await sendRaw("GET", "/api/auth/me", payload: nil)
    }

    private func sendRaw(
        _ method: String, _ path: String, payload: Payload?, accept: String = "application/json"
    ) async throws -> RawResponse {
        guard let base = baseURL else {
            throw ApiError(status: 0, message: "接続先サーバーが設定されていません。")
        }
        guard let url = URL(string: base + path) else {
            throw ApiError(status: 0, message: "接続先サーバーの URL が正しくありません。")
        }
        var headers = ["Accept": accept]
        if let payload {
            headers["Content-Type"] = payload.contentType
        }
        if method != "GET", let csrf = cookies[Self.csrfCookie] {
            headers[Self.csrfHeader] = csrf
        }
        let response: RawResponse
        do {
            response = try await transport.send(method: method, url: url, headers: headers, cookies: cookies, body: payload?.data)
        } catch let error as ApiError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            // 画面を離れて呼び出しが取り消されただけ。エラーとして表示しない
            throw CancellationError()
        } catch {
            Self.log.error("\(method) \(path) failed: \(String(describing: error), privacy: .public)")
            throw ApiError(
                status: 0,
                message: "サーバー（\(base)）に接続できません。Spring Boot が起動しているか、接続先の設定を確認してください。"
            )
        }
        for cookie in response.cookies {
            if cookie.deleted || cookie.value.isEmpty {
                cookies[cookie.name] = nil
            } else {
                cookies[cookie.name] = cookie.value
            }
        }
        return response
    }

    // MARK: - 変換

    private static let unreadable = "サーバーの応答を読み取れませんでした。接続先が TODO アプリのサーバーか確認してください。"

    private static func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ApiError(status: 200, message: unreadable)
        }
    }

    private struct ErrorBody: Decodable {
        let errors: [String]
    }

    /// エラー応答（{"errors": [...]}）を画面表示用の文字列にする
    private static func errorText(_ response: RawResponse) -> String {
        if let body = try? JSONDecoder().decode(ErrorBody.self, from: response.body), !body.errors.isEmpty {
            return body.errors.joined(separator: " / ")
        }
        switch response.status {
        case 401: return "サインインが必要です。"
        case 403: return "操作が拒否されました。もう一度お試しください。"
        case 404: return "見つかりません (404)。接続先が TODO アプリのサーバーか確認してください。"
        case 413: return "画像のサイズが大きすぎます。"
        default: return "エラーが発生しました (\(response.status))"
        }
    }
}
