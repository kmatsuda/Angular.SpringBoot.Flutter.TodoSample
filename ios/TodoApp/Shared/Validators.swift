import Foundation

/// 入力チェック（Angular 版・サーバー側・Flutter 版と同じルール）。エラーがなければ nil を返す。
nonisolated enum Validators {
    /// Angular の Validators.email と同じ形式
    private static let emailPattern =
        #"^(?=.{1,254}$)(?=.{1,64}@)[a-zA-Z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-zA-Z0-9!#$%&'*+/=?^_`{|}~-]+)*"#
        + #"@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$"#

    /// サーバー側（AuthDtos.PASSWORD_PATTERN）と同じ: 8〜64 文字の半角英数記号で、英字と数字を両方含む
    private static let passwordPattern = #"^(?=.*[A-Za-z])(?=.*\d)[\x21-\x7E]{8,64}$"#

    static let passwordHint = "8〜64文字の半角英数記号で、英字と数字を両方含めてください"

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    /// メールアドレス。`label` は必須エラーの文言に使う
    static func email(_ value: String, label: String = "メールアドレス", checkLength: Bool = true) -> String? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return "\(label)は必須です" }
        if checkLength && text.count > 254 { return "メールアドレスは254文字以内で入力してください" }
        if !matches(text, emailPattern) { return "メールアドレスの形式が正しくありません" }
        return nil
    }

    /// 入力必須
    static func required(_ value: String, label: String) -> String? {
        value.isEmpty ? "\(label)は必須です" : nil
    }

    /// 新しく設定するパスワード
    static func newPassword(_ value: String, label: String) -> String? {
        if value.isEmpty { return "\(label)は必須です" }
        if !matches(value, passwordPattern) { return passwordHint }
        return nil
    }

    /// 確認用パスワード（`original` と同じ値か）
    static func confirmPassword(_ value: String, original: String) -> String? {
        if value.isEmpty { return "確認用パスワードは必須です" }
        if !original.isEmpty && value != original { return "パスワードと確認用パスワードが一致しません" }
        return nil
    }

    /// 新規登録の確認コード（6 桁の数字。サーバー側の ActivateRequest と同じ）
    static func code(_ value: String) -> String? {
        if value.isEmpty { return "確認コードは必須です" }
        if !matches(value, #"^[0-9]{6}$"#) { return "確認コードは6桁の数字で入力してください" }
        return nil
    }

    /// TODO のタイトル
    static func todoTitle(_ value: String) -> String? {
        if value.isEmpty { return "タイトルは必須です" }
        if value.count > 100 { return "タイトルは100文字以内で入力してください" }
        return nil
    }

    /// TODO の説明
    static func todoDescription(_ value: String) -> String? {
        value.count > 1000 ? "説明は1000文字以内で入力してください" : nil
    }

    /// 接続先サーバーの URL
    static func serverURL(_ value: String) -> String? {
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "サーバーの URL は必須です" }
        if AuthService.normalizeServerURL(value) == nil { return "URL の形式が正しくありません（例: http://localhost:8080）" }
        return nil
    }
}
