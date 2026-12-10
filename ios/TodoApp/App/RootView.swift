import SwiftUI

/// 画面の切り替え（Flutter 版の app.dart の onGenerateRoute に相当）
struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $app.path) {
            screen(app.root)
                .id(app.rootID)
                .navigationDestination(for: Route.self) { screen($0) }
        }
        .tint(.accentColor)
    }

    @ViewBuilder
    private func screen(_ route: Route) -> some View {
        // サインインが必要な画面に未サインインで来たら、サインイン画面を出す
        let shown: Route = route.signedInOnly && app.auth.user == nil ? .signin() : route
        switch shown {
        case .startup: StartupPage()
        case .server(let firstTime, let error): ServerPage(firstTime: firstTime, error: error)
        case .signin(let args): SignInPage(args: args)
        case .signup: SignUpPage()
        case .forgotPassword: ForgotPasswordPage()
        case .mailLink(let expected): MailLinkPage(expected: expected)
        case .resetPassword(let token): ResetPasswordPage(token: token)
        case .confirmEmail(let token): ConfirmEmailPage(token: token)
        case .todos: TodosPage()
        case .todoEdit(let todo): TodoEditPage(todo: todo)
        case .password: ChangePasswordPage()
        case .account: AccountPage()
        }
    }
}
