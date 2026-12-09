import SwiftUI

/// メールアドレス変更の確認（メールの URL から開く）。ボタンを押して確定する。
struct ConfirmEmailPage: View {
    private enum Phase { case checking, ready, done, invalid }

    @Environment(AppModel.self) private var app
    let token: String

    @State private var phase = Phase.checking
    @State private var newEmail = ""
    @State private var error: String?
    @State private var submitting = false

    var body: some View {
        PageBody {
            if let error { MessageBox(alert: error) }
            SectionCard {
                switch phase {
                case .checking:
                    Paragraph("URL を確認しています...")
                case .ready:
                    Paragraph(boldText("メールアドレスを ", newEmail, " に変更します。"))
                    PrimaryButton(label: "変更を確定する", busy: submitting) { await confirm() }
                case .done:
                    MessageBox(notice: boldText("メールアドレスを ", newEmail, " に変更しました。次回から新しいアドレスでサインインしてください。"))
                case .invalid:
                    EmptyView()
                }
                if phase == .done || phase == .invalid {
                    if app.auth.user != nil {
                        LinkList(links: [("TODO 画面へ", { app.go(.todos) })])
                    } else {
                        LinkList(links: [("サインイン画面へ", { app.go(.signin()) })])
                    }
                }
            }
        }
        .appNavigationBar("メールアドレス変更の確認")
        .task { await check() }
    }

    private func check() async {
        guard phase == .checking else { return }
        if token.isEmpty {
            invalid("URL が正しくありません。メールに記載の URL をそのまま入力してください。")
            return
        }
        do {
            newEmail = try await app.auth.checkEmailChange(token: token)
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

    private func confirm() async {
        submitting = true
        error = nil
        do {
            try await app.auth.confirmEmailChange(token: token)
            phase = .done
        } catch {
            submitting = false
            self.error = errorMessage(error)
        }
    }
}
