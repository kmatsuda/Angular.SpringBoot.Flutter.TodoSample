import SwiftUI

/// 接続先サーバーの設定（初回起動時・サインイン画面から変更するとき）
struct ServerPage: View {
    @Environment(AppModel.self) private var app
    let firstTime: Bool

    @State private var url = ""
    @State private var error: String?
    @State private var submitted = false
    @State private var submitting = false

    init(firstTime: Bool, error: String?) {
        self.firstTime = firstTime
        _error = State(initialValue: error)
    }

    var body: some View {
        PageBody {
            if let error { MessageBox(alert: error) }
            SectionCard {
                Paragraph(
                    firstTime
                        ? "TODO アプリのサーバー（Spring Boot）の URL を入力してください。接続できると、この端末に保存されます。"
                        : "新しい接続先を入力してください。別のサーバーに変えると、保存してあるサインイン情報は消去されます。")
                FormField(
                    label: "サーバーの URL", text: $url, hint: "http://localhost:8080", keyboard: .URL,
                    contentType: .URL, submitLabel: .go, showErrors: submitted,
                    validate: Validators.serverURL, onSubmit: { Task { await submit() } })
                Paragraph(
                    "例: iOS シミュレーター・macOS は http://localhost:8080、"
                        + "実機は Mac の IP アドレス（http://192.168.x.x:8080）",
                    hint: true)
                PrimaryButton(label: "接続する", busy: submitting) { await submit() }
            }
        }
        .appNavigationBar("接続先サーバーの設定")
        .onAppear {
            if url.isEmpty { url = app.auth.serverURL ?? "http://localhost:8080" }
        }
    }

    private func submit() async {
        submitted = true
        guard Validators.serverURL(url) == nil, let normalized = AuthService.normalizeServerURL(url) else { return }
        submitting = true
        error = nil
        do {
            try await app.auth.connect(normalized)
        } catch {
            submitting = false
            self.error = errorMessage(error)
            return
        }
        await app.goAfterConnected()
    }
}
