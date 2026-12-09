import SwiftUI

/// メールに届いた URL を入力する画面（Flutter 版と同じく、アプリだけの画面）。
/// サーバーが送るメールの URL は Angular 版の画面を指すので、ここで貼り付けてもらい、
/// URL からトークンと用途（パスワード再設定 / メールアドレス変更）を読み取って該当の画面を開く。
struct MailLinkPage: View {
    @Environment(AppModel.self) private var app
    /// トークンだけが入力されたときに使う用途
    let expected: MailLinkKind?

    @State private var url = ""
    @State private var submitted = false

    var body: some View {
        PageBody {
            SectionCard {
                Paragraph("メールに記載されている URL をコピーして、下の欄に貼り付けてください。")
                FormField(
                    label: "メールに記載の URL", text: $url, hint: "http://localhost:4200/reset-password?token=...",
                    keyboard: .URL, lines: 2...4, showErrors: submitted, validate: validate)
                // PasteButton は貼り付けの許可を毎回求めずに済む
                PasteButton(payloadType: String.self) { strings in
                    if let text = strings.first {
                        url = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        submitted = true
                    }
                }
                .frame(maxWidth: .infinity)
                PrimaryButton(label: "次へ") { submit() }
            }
        }
        .appNavigationBar("メールの URL を入力")
    }

    private func validate(_ value: String) -> String? {
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "URL は必須です" }
        if MailLink.parse(value, expected: expected) == nil {
            return "URL が正しくありません。メールに記載の URL をそのまま貼り付けてください。"
        }
        return nil
    }

    private func submit() {
        submitted = true
        guard let link = MailLink.parse(url, expected: expected) else { return }
        app.openMailLink(link)
    }
}
