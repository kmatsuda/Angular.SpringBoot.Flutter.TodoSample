import SwiftUI

/// アカウント設定: メールアドレス変更・退会
struct AccountPage: View {
    @Environment(AppModel.self) private var app

    // メールアドレス変更
    @State private var newEmail = ""
    @State private var emailPassword = ""
    @State private var emailError: String?
    @State private var emailSentTo: String?
    @State private var emailSubmitted = false
    @State private var emailSubmitting = false
    @State private var emailFormID = 0

    // 退会
    @State private var withdrawPassword = ""
    @State private var understood = false
    @State private var withdrawError: String?
    @State private var withdrawSubmitted = false
    @State private var withdrawSubmitting = false
    @State private var confirmingWithdraw = false

    var body: some View {
        PageBody(subtitle: boldText("現在のメールアドレス: ", app.auth.user?.email ?? "")) {
            emailSection
            withdrawSection
            LinkList(links: [("TODO 画面に戻る", { app.go(.todos) })])
        }
        .signedInMenu(title: "アカウント設定", current: .account)
        .confirmDialog(
            "本当に退会しますか？ 登録した TODO はすべて削除され、元に戻せません。", ok: "退会する",
            isPresented: $confirmingWithdraw
        ) {
            Task { await withdraw() }
        }
    }

    private var emailSection: some View {
        SectionCard(title: "メールアドレスの変更") {
            if let sentTo = emailSentTo {
                MessageBox(
                    notice: boldText(
                        "", sentTo,
                        " に確認メールを送信しました。メールに記載の URL をこのアプリに入力すると変更が完了します（有効期限 24 時間）。"
                            + "変更が完了するまでは、現在のメールアドレスでサインインしてください。"))
                OutlineButton(label: "メールの URL を入力する") { app.push(.mailLink(.confirmEmail)) }
            }
            if let emailError { MessageBox(alert: emailError) }
            Group {
                FormField(
                    label: "新しいメールアドレス", text: $newEmail, keyboard: .emailAddress, contentType: .emailAddress,
                    showErrors: emailSubmitted, validate: { Validators.email($0, label: "新しいメールアドレス") })
                FormField(
                    label: "現在のパスワード", text: $emailPassword, secure: true, contentType: .password,
                    submitLabel: .send, showErrors: emailSubmitted,
                    validate: { Validators.required($0, label: "現在のパスワード") },
                    onSubmit: { Task { await changeEmail() } })
            }
            .id(emailFormID)
            PrimaryButton(label: "確認メールを送信", busy: emailSubmitting) { await changeEmail() }
        }
    }

    private var withdrawSection: some View {
        SectionCard(title: "退会") {
            Paragraph("退会すると、アカウントと登録した TODO がすべて削除されます。元に戻すことはできません。")
            if let withdrawError { MessageBox(alert: withdrawError) }
            FormField(
                label: "現在のパスワード", text: $withdrawPassword, secure: true, contentType: .password,
                submitLabel: .done, showErrors: withdrawSubmitted,
                validate: { Validators.required($0, label: "現在のパスワード") })
            CheckboxRow(
                label: "TODO がすべて削除されることを理解しました", isOn: $understood,
                error: withdrawSubmitted && !understood ? "確認のためチェックを入れてください" : nil)
            PrimaryButton(label: "退会する", busy: withdrawSubmitting, danger: true) {
                withdrawSubmitted = true
                if Validators.required(withdrawPassword, label: "現在のパスワード") == nil && understood {
                    confirmingWithdraw = true
                }
            }
        }
    }

    private func changeEmail() async {
        emailSubmitted = true
        guard Validators.email(newEmail, label: "新しいメールアドレス") == nil,
            Validators.required(emailPassword, label: "現在のパスワード") == nil
        else { return }
        let address = newEmail.trimmingCharacters(in: .whitespaces)
        emailSubmitting = true
        emailError = nil
        emailSentTo = nil
        do {
            _ = try await app.auth.requestEmailChange(newEmail: address, currentPassword: emailPassword)
            emailSubmitting = false
            emailSentTo = address
            newEmail = ""
            emailPassword = ""
            emailSubmitted = false
            emailFormID += 1
        } catch {
            emailSubmitting = false
            emailError = errorMessage(error)
        }
    }

    private func withdraw() async {
        withdrawSubmitting = true
        withdrawError = nil
        do {
            try await app.auth.withdraw(currentPassword: withdrawPassword)
        } catch {
            withdrawSubmitting = false
            withdrawError = errorMessage(error)
            return
        }
        app.go(.signin(SignInArgs(withdrawn: true)))
    }
}
