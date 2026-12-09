import SwiftUI

/// パスワード変更画面
struct ChangePasswordPage: View {
    @Environment(AppModel.self) private var app

    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var error: String?
    @State private var done = false
    @State private var submitted = false
    @State private var submitting = false
    @State private var formID = 0

    var body: some View {
        PageBody {
            if done { MessageBox(notice: "パスワードを変更しました。次回から新しいパスワードでサインインしてください。") }
            if let error { MessageBox(alert: error) }
            SectionCard {
                Group {
                    FormField(
                        label: "現在のパスワード", text: $current, secure: true, contentType: .password,
                        showErrors: submitted, validate: { Validators.required($0, label: "現在のパスワード") })
                    FormField(
                        label: "新しいパスワード", text: $new, helper: Validators.passwordHint, secure: true,
                        contentType: .newPassword, showErrors: submitted,
                        validate: { Validators.newPassword($0, label: "新しいパスワード") })
                    FormField(
                        label: "新しいパスワード（確認のためもう一度）", text: $confirm, secure: true,
                        contentType: .newPassword, submitLabel: .done, showErrors: submitted,
                        validate: { Validators.confirmPassword($0, original: new) },
                        onSubmit: { Task { await submit() } })
                }
                .id(formID)
                PrimaryButton(label: "変更する", busy: submitting) { await submit() }
                LinkList(links: [("TODO 画面に戻る", { app.go(.todos) })])
            }
        }
        .signedInMenu(title: "パスワード変更", current: .password)
    }

    private func submit() async {
        submitted = true
        guard Validators.required(current, label: "現在のパスワード") == nil,
            Validators.newPassword(new, label: "新しいパスワード") == nil,
            Validators.confirmPassword(confirm, original: new) == nil
        else { return }
        submitting = true
        error = nil
        done = false
        do {
            try await app.auth.changePassword(current: current, new: new, confirm: confirm)
            submitting = false
            done = true
            current = ""
            new = ""
            confirm = ""
            submitted = false
            formID += 1
        } catch {
            submitting = false
            self.error = errorMessage(error)
        }
    }
}
