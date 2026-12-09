import Foundation
import Observation

/// サインイン中のユーザー
nonisolated struct User: Decodable, Equatable {
    let id: Int
    let email: String
}

/// 起動時・接続時の自動サインインの結果
enum AutoSignInResult: Equatable {
    /// サインインできた
    case signedIn
    /// 保存済みの認証情報がない
    case noCredentials
    /// 保存済みの認証情報ではサインインできなかった（`AuthService.autoSignInError` に理由）
    case failed
}

/// 接続先サーバー・認証 API（/api/auth）・アカウント API（/api/account）。
/// Flutter 版（Angular 版の AuthService に、接続先とサインイン情報の端末保存を加えたもの）と同じ動き。
@Observable
final class AuthService {
    @ObservationIgnored let api: ApiClient
    @ObservationIgnored let store: LocalStore

    /// サインイン中のユーザー（未サインインなら nil）
    private(set) var user: User?

    private(set) var serverURL: String?

    /// 自動サインインに失敗した理由
    private(set) var autoSignInError: String?

    /// セッションが切れて再サインインもできなかったとき（サインイン画面へ移動させる）
    @ObservationIgnored var onSessionExpired: (() -> Void)?

    @ObservationIgnored private var signingInAgain: Task<Bool, Never>?

    init(api: ApiClient, store: LocalStore) {
        self.api = api
        self.store = store
        api.onUnauthorized = { [weak self] in
            await self?.signInAgain() ?? false
        }
    }

    // MARK: - 接続先サーバー

    /// 入力された接続先を http(s)://ホスト[:ポート] の形にそろえる。正しくなければ nil
    nonisolated static func normalizeServerURL(_ input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        if !text.contains("://") { text = "http://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        guard let components = URLComponents(string: text),
            let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
            let host = components.host, !host.isEmpty
        else { return nil }
        return text
    }

    private func setServer(_ url: String) {
        api.baseURL = url
        serverURL = url
    }

    /// 保存済みの接続先を読み込む。未設定なら nil
    func loadSavedServer() -> String? {
        let url = store.loadServerURL()
        if let url { setServer(url) }
        return url
    }

    /// 接続先に接続できるか確かめる（/api/auth/me を呼ぶ）。できなければ ApiError
    func checkConnection() async throws {
        _ = try await loadCurrentUser()
    }

    /// 接続先を変えて接続を確かめ、成功したら端末に保存する。
    /// 別のサーバーに変えたときは、保存済みのサインイン情報を消す。
    func connect(_ url: String) async throws {
        let previous = store.loadServerURL()
        setServer(url)
        user = nil
        _ = try await loadCurrentUser()
        store.saveServerURL(url)
        if let previous, previous != url {
            store.clearCredentials()
        }
    }

    // MARK: - サインイン

    /// 保存済みのメールアドレスとパスワードでサインインする
    func autoSignIn() async -> AutoSignInResult {
        autoSignInError = nil
        guard let credentials = store.loadCredentials() else { return .noCredentials }
        do {
            _ = try await login(email: credentials.email, password: credentials.password)
            return .signedIn
        } catch {
            autoSignInError = errorMessage(error)
            if (error as? ApiError)?.status == 401 {
                // パスワードが変わった・退会したなど。何度も失敗して回数制限にかからないよう消す
                store.clearPassword()
            }
            return .failed
        }
    }

    /// サインイン画面に初期表示するメールアドレス
    func savedEmail() -> String? {
        store.loadEmail()
    }

    /// サインイン。成功したらメールアドレスとパスワードを端末に保存する
    @discardableResult
    func login(email: String, password: String) async throws -> User {
        let user: User = try await api.request("POST", "/api/auth/login", body: ["email": email, "password": password])
        signedIn(user, password: password)
        return user
    }

    /// サインアウト。次回は自動でサインインしないよう、保存したパスワードを消す（メールアドレスは残す）
    func logout() async {
        // サーバーに届かなくても端末側はサインアウトする
        try? await api.requestNoContent("POST", "/api/auth/logout")
        store.clearPassword()
        clear()
    }

    // MARK: - 新規登録

    private struct MessageResponse: Decodable {
        let message: String
    }

    private struct EmailResponse: Decodable {
        let email: String
    }

    func register(email: String) async throws -> String {
        let response: MessageResponse = try await api.request("POST", "/api/auth/register", body: ["email": email])
        return response.message
    }

    /// メールで届いた 6 桁の確認コードとパスワードで登録を完了し、サインインする
    @discardableResult
    func activate(email: String, code: String, password: String, passwordConfirm: String) async throws -> User {
        let user: User = try await api.request(
            "POST", "/api/auth/activate",
            body: ["email": email, "code": code, "password": password, "passwordConfirm": passwordConfirm])
        signedIn(user, password: password)
        return user
    }

    // MARK: - パスワード再設定（サインイン前）

    func requestPasswordReset(email: String) async throws -> String {
        let response: MessageResponse = try await api.request(
            "POST", "/api/auth/password-reset/request", body: ["email": email])
        return response.message
    }

    func checkPasswordReset(token: String) async throws -> String {
        let response: EmailResponse = try await api.request("GET", "/api/auth/password-reset/\(Self.encode(token))")
        return response.email
    }

    @discardableResult
    func resetPassword(token: String, password: String, passwordConfirm: String) async throws -> User {
        let user: User = try await api.request(
            "POST", "/api/auth/password-reset",
            body: ["token": token, "password": password, "passwordConfirm": passwordConfirm])
        signedIn(user, password: password)
        return user
    }

    // MARK: - アカウント（サインイン中）

    /// パスワード変更。成功したら保存してあるパスワードも新しいものにする
    func changePassword(current: String, new: String, confirm: String) async throws {
        try await api.requestNoContent(
            "PUT", "/api/account/password",
            body: ["currentPassword": current, "newPassword": new, "newPasswordConfirm": confirm])
        if let user {
            store.saveCredentials(Credentials(email: user.email, password: new))
        }
    }

    func requestEmailChange(newEmail: String, currentPassword: String) async throws -> String {
        let response: MessageResponse = try await api.request(
            "PUT", "/api/account/email", body: ["newEmail": newEmail, "currentPassword": currentPassword])
        return response.message
    }

    /// メールアドレス変更 URL の確認。変更後のアドレスを返す
    func checkEmailChange(token: String) async throws -> String {
        let response: EmailResponse = try await api.request("GET", "/api/account/email/confirm/\(Self.encode(token))")
        return response.email
    }

    /// メールアドレス変更の確定。サインイン中なら、表示と保存してあるメールアドレスを新しいものにする
    @discardableResult
    func confirmEmailChange(token: String) async throws -> String {
        let response: EmailResponse = try await api.request("POST", "/api/account/email/confirm", body: ["token": token])
        let before = user
        let after = try await loadCurrentUser()
        if let before, let after, after.id == before.id,
            let saved = store.loadCredentials(), saved.email == before.email
        {
            store.saveCredentials(Credentials(email: after.email, password: saved.password))
        }
        return response.email
    }

    /// 退会。保存してあるサインイン情報もすべて消す
    func withdraw(currentPassword: String) async throws {
        try await api.requestNoContent("POST", "/api/account/withdraw", body: ["currentPassword": currentPassword])
        store.clearCredentials()
        clear()
    }

    // MARK: - 内部処理

    private static func encode(_ token: String) -> String {
        token.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? token
    }

    private func loadCurrentUser() async throws -> User? {
        let current: User? = try await api.requestOptional("GET", "/api/auth/me")
        user = current
        return current
    }

    private func signedIn(_ user: User, password: String) {
        store.saveCredentials(Credentials(email: user.email, password: password))
        self.user = user
    }

    private func clear() {
        user = nil
        api.clearCookies()
    }

    /// セッション切れ（401）のとき、保存済みの認証情報でサインインし直す。同時に何件来ても 1 回だけ行う
    private func signInAgain() async -> Bool {
        if let signingInAgain {
            return await signingInAgain.value
        }
        let task = Task { () -> Bool in
            defer { signingInAgain = nil }
            if await autoSignIn() == .signedIn {
                return true
            }
            clear()
            onSessionExpired?()
            return false
        }
        signingInAgain = task
        return await task.value
    }
}
