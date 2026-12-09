import Foundation
import Security

/// サインインに使うユーザー ID（メールアドレス）とパスワード
nonisolated struct Credentials: Equatable {
    let email: String
    let password: String
}

/// 端末に保存する情報（接続先サーバー・サインイン情報）
protocol LocalStore: AnyObject {
    func loadServerURL() -> String?
    func saveServerURL(_ url: String)

    /// メールアドレスとパスワードが両方そろっているときだけ返す
    func loadCredentials() -> Credentials?

    /// サインイン画面の初期表示用（パスワードを消した後も残る）
    func loadEmail() -> String?
    func saveCredentials(_ credentials: Credentials)

    /// サインアウトしたときなど。メールアドレスは残す
    func clearPassword()

    /// 退会・接続先の変更など。メールアドレスもパスワードも消す
    func clearCredentials()
}

/// 実機用の保存先。接続先は UserDefaults、メールアドレスとパスワードはキーチェーンに置く。
final class DeviceLocalStore: LocalStore {
    private static let serverURLKey = "serverUrl"
    private let keychain = Keychain(service: (Bundle.main.bundleIdentifier ?? "TodoApp") + ".credentials")

    func loadServerURL() -> String? {
        UserDefaults.standard.string(forKey: Self.serverURLKey)
    }

    func saveServerURL(_ url: String) {
        UserDefaults.standard.set(url, forKey: Self.serverURLKey)
    }

    func loadCredentials() -> Credentials? {
        guard let email = keychain.read("email"), let password = keychain.read("password") else { return nil }
        return Credentials(email: email, password: password)
    }

    func loadEmail() -> String? {
        keychain.read("email")
    }

    func saveCredentials(_ credentials: Credentials) {
        keychain.write(credentials.email, for: "email")
        keychain.write(credentials.password, for: "password")
    }

    func clearPassword() {
        keychain.delete("password")
    }

    func clearCredentials() {
        keychain.delete("email")
        keychain.delete("password")
    }
}

/// メモリ上の保存先（テスト・プレビュー用）
final class MemoryLocalStore: LocalStore {
    var serverURL: String?
    var email: String?
    var password: String?

    init(serverURL: String? = nil, email: String? = nil, password: String? = nil) {
        self.serverURL = serverURL
        self.email = email
        self.password = password
    }

    func loadServerURL() -> String? { serverURL }
    func saveServerURL(_ url: String) { serverURL = url }

    func loadCredentials() -> Credentials? {
        guard let email, let password else { return nil }
        return Credentials(email: email, password: password)
    }

    func loadEmail() -> String? { email }

    func saveCredentials(_ credentials: Credentials) {
        email = credentials.email
        password = credentials.password
    }

    func clearPassword() { password = nil }

    func clearCredentials() {
        email = nil
        password = nil
    }
}

/// キーチェーン（汎用パスワード）の読み書き。端末のロック解除後だけ読めて、バックアップで他の端末には移らない。
private struct Keychain {
    let service: String

    private func query(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    func read(_ account: String) -> String? {
        var q = query(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func write(_ value: String, for account: String) {
        delete(account)
        var q = query(account)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }

    func delete(_ account: String) {
        SecItemDelete(query(account) as CFDictionary)
    }
}
