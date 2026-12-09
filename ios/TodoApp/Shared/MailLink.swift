import Foundation

/// メールで届く URL の種類
nonisolated enum MailLinkKind: Hashable {
    /// パスワード再設定（/reset-password?token=...）
    case resetPassword
    /// メールアドレス変更の確認（/confirm-email?token=...）
    case confirmEmail
}

/// メールに書かれた URL（サーバーは Angular 版の画面の URL を送るので、そこからトークンを取り出す）
nonisolated struct MailLink: Equatable {
    let kind: MailLinkKind
    let token: String

    /// URL（またはトークンだけ）を読み取る。読み取れなければ nil。
    /// トークンだけのときは `expected` の種類とみなす。
    static func parse(_ input: String, expected: MailLinkKind? = nil) -> MailLink? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        if text.range(of: #"^[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil {
            return expected.map { MailLink(kind: $0, token: text) }
        }
        guard let components = URLComponents(string: text),
            let token = components.queryItems?.first(where: { $0.name == "token" })?.value, !token.isEmpty
        else { return nil }
        let page = components.path.split(separator: "/").last.map(String.init)
        let kind: MailLinkKind? =
            switch page {
            case "reset-password": .resetPassword
            case "confirm-email": .confirmEmail
            default: expected
            }
        return kind.map { MailLink(kind: $0, token: token) }
    }
}
