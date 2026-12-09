import SwiftUI

/// サインイン画面
struct SignInPage: View {
    @Environment(AppModel.self) private var app
    let args: SignInArgs

    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    @State private var submitted = false
    @State private var submitting = false

    init(args: SignInArgs) {
        self.args = args
        _error = State(initialValue: args.error)
    }

    var body: some View {
        PageBody {
            if args.withdrawn {
                MessageBox(notice: "退会手続きが完了しました。ご利用ありがとうございました。")
            } else if args.expired {
                MessageBox(notice: "サインインの有効期限が切れたか、別の場所でパスワードが変更されました。もう一度サインインしてください。")
            }
            if let error { MessageBox(alert: error) }
            SectionCard {
                FormField(
                    label: "メールアドレス", text: $email, keyboard: .emailAddress, contentType: .username,
                    showErrors: submitted, validate: { Validators.email($0, checkLength: false) })
                FormField(
                    label: "パスワード", text: $password, secure: true, contentType: .password, submitLabel: .done,
                    showErrors: submitted, validate: { Validators.required($0, label: "パスワード") },
                    onSubmit: { Task { await submit() } })
                PrimaryButton(label: "サインイン", busy: submitting) { await submit() }
                LinkList(links: [
                    ("パスワードを忘れた方はこちら", { app.push(.forgotPassword) }),
                    ("新規ユーザー登録はこちら", { app.push(.signup) }),
                    ("メールに届いた URL を入力する", { app.push(.mailLink()) }),
                ])
            }
            SectionCard {
                Paragraph(boldText("接続先: ", app.auth.serverURL ?? ""), hint: true)
                LinkList(links: [("接続先サーバーを変更する", { app.push(.server()) })])
            }
        }
        .appNavigationBar("サインイン")
        .onAppear {
            // 前回サインインしたメールアドレスを入れておく
            if email.isEmpty, let saved = app.auth.savedEmail() { email = saved }
        }
    }

    private func submit() async {
        submitted = true
        guard Validators.email(email, checkLength: false) == nil,
            Validators.required(password, label: "パスワード") == nil
        else { return }
        submitting = true
        error = nil
        do {
            try await app.auth.login(email: email.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            submitting = false
            self.error = errorMessage(error)
            return
        }
        app.go(.todos)
    }
}
