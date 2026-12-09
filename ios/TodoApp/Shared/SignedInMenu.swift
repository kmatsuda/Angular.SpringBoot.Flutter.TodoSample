import SwiftUI

/// サインイン後の画面のメニュー。Angular 版のヘッダー（TODO / パスワード変更 / アカウント設定 / メールアドレス / サインアウト）を
/// ナビゲーションバー右上のメニューにまとめる（Flutter 版の SignedInScaffold のドロワーに相当）。
private struct SignedInMenu: ViewModifier {
    @Environment(AppModel.self) private var app
    let title: String
    /// 表示中の画面（メニューで印を付ける）
    let current: Route

    func body(content: Content) -> some View {
        content
            .appNavigationBar(title)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Section(app.auth.user?.email ?? "") {
                            item("TODO", "checklist", .todos)
                            item("パスワード変更", "key", .password)
                            item("アカウント設定", "person.crop.circle", .account)
                        }
                        Button("サインアウト", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            Task {
                                await app.auth.logout()
                                app.go(.signin())
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .accessibilityLabel("メニュー")
                    }
                }
            }
    }

    private func item(_ label: String, _ image: String, _ route: Route) -> some View {
        Button {
            if route != current { app.go(route) }
        } label: {
            Label(label, systemImage: route == current ? "checkmark" : image)
        }
    }
}

extension View {
    func signedInMenu(title: String, current: Route) -> some View {
        modifier(SignedInMenu(title: title, current: current))
    }
}
