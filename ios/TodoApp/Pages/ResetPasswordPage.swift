import SwiftUI

/// パスワード再設定メールの URL から開く画面（Angular 版の /reset-password）。
/// 新しいパスワードを 2 回入力 → 完了後 TODO 画面へ
struct ResetPasswordPage: View {
    private enum Phase { case checking, ready, invalid }

    @Environment(AppModel.self) private var app
    let token: String

    @State private var phase = Phase.checking
    @State private var email = ""
    @State private var password = ""
    @State private var passwordConfirm = ""
    @State private var error: String?
    @State private var submitted = false
    @State private var submitting = false

    var body: some View {
        PageBody {
            if let error { MessageBox(alert: error) }
            SectionCard {
                switch phase {
                case .checking:
                    Paragraph("URL を確認しています...")
                case .invalid:
                    LinkList(links: [
                        ("パスワードの再設定をやり直す", { app.replaceTop(.forgotPassword) }),
                        ("サインイン画面へ", { app.go(.signin()) }),
                    ])
                case .ready:
                    Paragraph(boldText("", email, " の新しいパスワードを設定してください。設定すると、他のブラウザや端末でのサインインは解除されます。"))
                    FormField(
                        label: "パスワード", text: $password, helper: Validators.passwordHint, secure: true,
                        contentType: .newPassword, showErrors: submitted,
                        validate: { Validators.newPassword($0, label: "パスワード") })
                    FormField(
                        label: "パスワード（確認のためもう一度）", text: $passwordConfirm, secure: true,
                        contentType: .newPassword, submitLabel: .done, showErrors: submitted,
                        validate: { Validators.confirmPassword($0, original: password) },
                        onSubmit: { Task { await submit() } })
                    PrimaryButton(label: "パスワードを再設定する", busy: submitting) { await submit() }
                }
            }
        }
        .appNavigationBar("新しいパスワードの設定")
        .task { await check() }
    }

    private func check() async {
        guard phase == .checking else { return }
        if token.isEmpty {
            invalid("URL が正しくありません。メールに記載の URL をそのまま入力してください。")
            return
        }
        do {
            email = try await app.auth.checkPasswordReset(token: token)
            phase = .ready
        } catch {
            if isCancellation(error) { return }  // 画面がまた表示されたときに確認し直す
            invalid(errorMessage(error))
        }
    }

    private func invalid(_ message: String) {
        phase = .invalid
        error = message
    }

    private func submit() async {
        submitted = true
        guard Validators.newPassword(password, label: "パスワード") == nil,
            Validators.confirmPassword(passwordConfirm, original: password) == nil
        else { return }
        submitting = true
        error = nil
        do {
            try await app.auth.resetPassword(token: token, password: password, passwordConfirm: passwordConfirm)
        } catch {
            submitting = false
            self.error = errorMessage(error)
            return
        }
        app.go(.todos)
    }
}
