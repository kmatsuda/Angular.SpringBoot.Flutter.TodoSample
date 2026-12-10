import Foundation
import Observation

/// サインイン画面への引数（Angular 版のクエリパラメーター expired / withdrawn に相当）
nonisolated struct SignInArgs: Hashable {
    var expired = false
    var withdrawn = false
    var error: String?
}

/// 画面（Angular 版のパスに合わせる）
nonisolated enum Route: Hashable {
    /// 起動画面（接続を確かめて振り分ける）
    case startup
    /// 接続先サーバーの設定。`firstTime` は初回起動（戻る先がない）、`error` は保存済みの接続先に接続できなかった理由
    case server(firstTime: Bool = false, error: String? = nil)
    case signin(SignInArgs = SignInArgs())
    case signup
    case forgotPassword
    /// メールの URL の入力。引数はトークンだけが入力されたときの用途
    case mailLink(MailLinkKind? = nil)
    case resetPassword(token: String)
    case confirmEmail(token: String)
    case todos
    /// TODO の新規追加（nil）・編集
    case todoEdit(Todo? = nil)
    case password
    case account

    /// サインインが必要な画面（Angular 版の authGuard）
    var signedInOnly: Bool {
        switch self {
        case .todos, .todoEdit, .password, .account: true
        default: false
        }
    }
}

/// アプリ全体の状態: サービスと画面の移動（Flutter 版の AppScope と Routes に相当）
@Observable
final class AppModel {
    @ObservationIgnored let auth: AuthService
    @ObservationIgnored let todos: TodoService

    /// いちばん下の画面
    private(set) var root: Route = .startup
    /// `go` のたびに変わる。同じ画面へ移動したときも作り直すため
    private(set) var rootID = 0
    /// root の上に積んだ画面
    var path: [Route] = []

    init(auth: AuthService, todos: TodoService) {
        self.auth = auth
        self.todos = todos
        // セッションが切れて再サインインもできなかったら、サインイン画面へ
        auth.onSessionExpired = { [weak self] in
            self?.go(.signin(SignInArgs(expired: true)))
        }
    }

    /// 実機・シミュレーター用（URLSession とキーチェーンを使う）
    static func live() -> AppModel {
        let api = ApiClient(transport: URLSessionTransport())
        return AppModel(auth: AuthService(api: api, store: DeviceLocalStore()), todos: TodoService(api: api))
    }

    /// それまでの画面を消して移動する（戻るボタンで戻らない）
    func go(_ route: Route) {
        path = []
        root = route
        rootID += 1
    }

    /// 画面を積む（戻るボタンで戻れる）
    func push(_ route: Route) {
        path.append(route)
    }

    /// いちばん上の画面を入れ替える
    func replaceTop(_ route: Route) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    /// メールの URL の種類に応じた画面へ移動する
    func openMailLink(_ link: MailLink) {
        switch link.kind {
        case .resetPassword: replaceTop(.resetPassword(token: link.token))
        case .confirmEmail: replaceTop(.confirmEmail(token: link.token))
        }
    }

    /// 接続できた後の移動先: 保存済みの認証情報でサインインできれば TODO 画面、できなければサインイン画面
    func goAfterConnected() async {
        switch await auth.autoSignIn() {
        case .signedIn: go(.todos)
        case .failed: go(.signin(SignInArgs(error: auth.autoSignInError)))
        case .noCredentials: go(.signin())
        }
    }
}
