import SwiftUI

/// 起動画面。接続先が未設定なら設定画面、設定済みなら接続を確かめてサインインへ進む
struct StartupPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("サーバーに接続しています...")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.pageBackground)
        .toolbar(.hidden, for: .navigationBar)
        .task { await start() }
    }

    private func start() async {
        guard app.auth.loadSavedServer() != nil else {
            app.go(.server(firstTime: true))
            return
        }
        do {
            try await app.auth.checkConnection()
        } catch {
            if isCancellation(error) { return }
            app.go(.server(firstTime: true, error: errorMessage(error)))
            return
        }
        await app.goAfterConnected()
    }
}
