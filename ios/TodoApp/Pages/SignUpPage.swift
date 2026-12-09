import SwiftUI

/// 新規ユーザー登録画面（2 段階。Angular 版の /signup と同じ）
///
/// 1. メールアドレスを入力 → 6 桁の確認コードをメールで送信
/// 2. 確認コードとパスワード（2 回）を入力 → 登録完了・サインインして TODO 画面へ
struct SignUpPage: View {
    @Environment(AppModel.self) private var app

    @State private var email = ""
    @State private var code = ""
    @State private var password = ""
    @State private var passwordConfirm = ""
    @State private var error: String?
    @State private var notice: String?
    @State private var submitting = false
    @State private var emailSubmitted = false
    @State private var codeSubmitted = false
    /// 確認コードの送信先（送信後に 2 段階目を表示）
    @State private var sentTo: String?

    var body: some View {
        PageBody {
            if let notice { MessageBox(notice: notice) }
            if let error { MessageBox(alert: error) }
            SectionCard(title: sentTo != nil ? "確認コードを入力" : nil) {
                if let sentTo {
                    codeStep(sentTo)
                } else {
                    emailStep
                }
                LinkList(links: [("サインイン画面に戻る", { app.go(.signin()) })])
            }
        }
        .appNavigationBar("新規ユーザー登録")
    }

    @ViewBuilder
    private var emailStep: some View {
        Paragraph("登録するメールアドレスを入力してください。6 桁の確認コードをお送りします。")
        FormField(
            label: "メールアドレス", text: $email, hint: "例: taro@example.com", keyboard: .emailAddress,
            contentType: .emailAddress, submitLabel: .send, showErrors: emailSubmitted,
            validate: { Validators.email($0) }, onSubmit: { Task { await sendCode() } })
        PrimaryButton(label: "確認コードを送信", busy: submitting) { await sendCode() }
    }

    @ViewBuilder
    private func codeStep(_ sentTo: String) -> some View {
        Paragraph(boldText("", sentTo, " 宛てに 6 桁の確認コードを送信しました（有効期限は 30 分です）。"))
        Paragraph("確認コードとパスワードを入力して、登録を完了してください。")
        FormField(
            label: "確認コード（6 桁）", text: $code, hint: "123456", keyboard: .numberPad, contentType: .oneTimeCode,
            digits: 6, large: true, showErrors: codeSubmitted, validate: Validators.code)
        FormField(
            label: "パスワード", text: $password, helper: Validators.passwordHint, secure: true,
            contentType: .newPassword, showErrors: codeSubmitted,
            validate: { Validators.newPassword($0, label: "パスワード") })
        FormField(
            label: "パスワード（確認のためもう一度）", text: $passwordConfirm, secure: true, contentType: .newPassword,
            submitLabel: .done, showErrors: codeSubmitted,
            validate: { Validators.confirmPassword($0, original: password) },
            onSubmit: { Task { await activate() } })
        PrimaryButton(label: "登録を完了する", busy: submitting) { await activate() }
        Paragraph("メールが届かない場合は、迷惑メールフォルダーをご確認いただくか、確認コードを再送してください。", hint: true)
        OutlineButton(label: "確認コードを再送する", disabled: submitting) { Task { await resend() } }
        OutlineButton(label: "メールアドレスを変更する", disabled: submitting) { changeEmail() }
    }

    /// 1 段階目: 確認コードを送る
    private func sendCode() async {
        emailSubmitted = true
        guard Validators.email(email) == nil else { return }
        await send(email.trimmingCharacters(in: .whitespaces))
    }

    /// 確認コードを送り直す（前のコードは使えなくなる）
    private func resend() async {
        guard let sentTo else { return }
        code = ""
        await send(sentTo, notice: "確認コードを再送しました。新しいメールに記載のコードを入力してください。")
    }

    private func send(_ address: String, notice: String? = nil) async {
        submitting = true
        error = nil
        self.notice = nil
        do {
            _ = try await app.auth.register(email: address)
            submitting = false
            sentTo = address
            self.notice = notice
        } catch {
            submitting = false
            self.error = errorMessage(error)
        }
    }

    /// 2 段階目: 確認コードとパスワードで登録を完了する
    private func activate() async {
        codeSubmitted = true
        guard let sentTo, Validators.code(code) == nil,
            Validators.newPassword(password, label: "パスワード") == nil,
            Validators.confirmPassword(passwordConfirm, original: password) == nil
        else { return }
        submitting = true
        error = nil
        notice = nil
        do {
            try await app.auth.activate(email: sentTo, code: code, password: password, passwordConfirm: passwordConfirm)
        } catch {
            submitting = false
            self.error = errorMessage(error)
            return
        }
        app.go(.todos)
    }

    /// メールアドレスの入力からやり直す
    private func changeEmail() {
        code = ""
        password = ""
        passwordConfirm = ""
        codeSubmitted = false
        sentTo = nil
        error = nil
        notice = nil
    }
}
