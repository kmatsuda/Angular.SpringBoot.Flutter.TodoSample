import SwiftUI

/// パスワードを忘れたとき: メールアドレスを入力して再設定メールを受け取る
struct ForgotPasswordPage: View {
    @Environment(AppModel.self) private var app

    @State private var email = ""
    @State private var error: String?
    @State private var submitted = false
    @State private var submitting = false
    @State private var sentTo: String?

    var body: some View {
        PageBody {
            if let error { MessageBox(alert: error) }
            SectionCard(title: sentTo != nil ? "メールを送信しました" : nil) {
                if let sentTo {
                    Paragraph(boldText("", sentTo, " が登録済みであれば、パスワード再設定用の URL をお送りしました。"))
                    Paragraph("メールに記載の URL をこのアプリに入力し、新しいパスワードを設定してください（URL の有効期限は 1 時間です）。")
                    Paragraph("メールが届かない場合は、入力したアドレスに誤りがないか、迷惑メールフォルダーに入っていないかをご確認ください。", hint: true)
                    PrimaryButton(label: "メールの URL を入力する") { app.push(.mailLink(.resetPassword)) }
                } else {
                    Paragraph("登録したメールアドレスを入力してください。パスワード再設定用の URL をお送りします。")
                    FormField(
                        label: "メールアドレス", text: $email, keyboard: .emailAddress, contentType: .username,
                        submitLabel: .send, showErrors: submitted, validate: { Validators.email($0) },
                        onSubmit: { Task { await submit() } })
                    PrimaryButton(label: "再設定メールを送信", busy: submitting) { await submit() }
                }
                LinkList(links: [("サインイン画面に戻る", { app.go(.signin()) })])
            }
        }
        .appNavigationBar("パスワードの再設定")
    }

    private func submit() async {
        submitted = true
        guard Validators.email(email) == nil else { return }
        let address = email.trimmingCharacters(in: .whitespaces)
        submitting = true
        error = nil
        do {
            _ = try await app.auth.requestPasswordReset(email: address)
            submitting = false
            sentTo = address
        } catch {
            submitting = false
            self.error = errorMessage(error)
        }
    }
}
