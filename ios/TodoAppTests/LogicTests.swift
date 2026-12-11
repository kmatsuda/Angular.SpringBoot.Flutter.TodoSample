import Foundation
import Testing
import UIKit

@testable import TodoApp

// Flutter 版の test/logic_test.dart と同じ内容

@Suite("接続先 URL の整形")
struct ServerURLTests {
    @Test("スキームを補い、末尾のスラッシュを取る")
    func normalize() {
        #expect(AuthService.normalizeServerURL(" localhost:8080/ ") == "http://localhost:8080")
        #expect(AuthService.normalizeServerURL("https://todo.example.com") == "https://todo.example.com")
    }

    @Test("正しくない URL は nil")
    func invalid() {
        #expect(AuthService.normalizeServerURL("") == nil)
        #expect(AuthService.normalizeServerURL("ftp://example.com") == nil)
    }
}

@Suite("メールの URL の読み取り")
struct MailLinkTests {
    @Test("画面のパスから用途を判断する")
    func kindFromPath() throws {
        let link = try #require(MailLink.parse("http://localhost:4200/reset-password?token=abc_DEF-1"))
        #expect(link.kind == .resetPassword)
        #expect(link.token == "abc_DEF-1")
        #expect(MailLink.parse("http://localhost:4200/confirm-email?token=x")?.kind == .confirmEmail)
    }

    @Test("トークンだけなら期待する用途とみなす")
    func tokenOnly() {
        #expect(MailLink.parse("abc", expected: .resetPassword)?.kind == .resetPassword)
        #expect(MailLink.parse("abc") == nil)
    }

    @Test("token が無い URL は読み取れない")
    func noToken() {
        #expect(MailLink.parse("http://localhost:4200/reset-password") == nil)
        #expect(MailLink.parse("http://localhost:4200/activate?token=x") == nil, "新規登録は URL を使わない")
    }
}

@Suite("入力チェック")
struct ValidatorTests {
    @Test("確認コードは 6 桁の数字")
    func code() {
        #expect(Validators.code("012345") == nil)
        #expect(Validators.code("") == "確認コードは必須です")
        #expect(Validators.code("12345") == "確認コードは6桁の数字で入力してください")
        #expect(Validators.code("12345a") == "確認コードは6桁の数字で入力してください")
        #expect(Validators.code("１２３４５６") == "確認コードは6桁の数字で入力してください", "全角数字は不可")
    }

    @Test("パスワードは英字と数字を両方含む 8〜64 文字")
    func password() {
        #expect(Validators.newPassword("password1", label: "パスワード") == nil)
        #expect(Validators.newPassword("password", label: "パスワード") == Validators.passwordHint)
        #expect(Validators.newPassword("pass1", label: "パスワード") == Validators.passwordHint)
        #expect(Validators.newPassword("パスワードpassword1", label: "パスワード") == Validators.passwordHint)
    }

    @Test("メールアドレスの形式")
    func email() {
        #expect(Validators.email("taro@example.com") == nil)
        #expect(Validators.email("taro") == "メールアドレスの形式が正しくありません")
        #expect(Validators.email("") == "メールアドレスは必須です")
    }

    @Test("TODO の更新日時を表示用に整える")
    func dateText() {
        #expect(Todo.display("2026-12-09T10:00:00") == "2026/12/09 10:00")
        #expect(Todo.display("2026-12-09T10:00:00.123456") == "2026/12/09 10:00")
    }
}

@Suite("添付する写真の加工")
struct PickedPhotoTests {
    @Test("長辺 1600px 以下の JPEG にする")
    func resize() throws {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let large = UIGraphicsImageRenderer(size: CGSize(width: 4000, height: 3000), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4000, height: 3000))
        }
        let png = try #require(large.pngData())
        let photo = try #require(PickedPhoto.make(from: png))
        #expect(photo.data.starts(with: [0xFF, 0xD8, 0xFF]), "JPEG")
        let image = try #require(UIImage(data: photo.data))
        #expect(image.size.width * image.scale == 1600)
        #expect(image.size.height * image.scale == 1200)
    }

    @Test("画像でなければ nil")
    func notImage() {
        #expect(PickedPhoto.make(from: Data("hello".utf8)) == nil)
    }

    @Test("ファイル名から Content-Type を決める")
    func contentType() {
        #expect(TodoService.contentType("photo.jpg") == "image/jpeg")
        #expect(TodoService.contentType("IMG_0001.HEIC") == "image/heic")
        #expect(TodoService.contentType("a.png") == "image/png")
    }
}

@Suite("サーバーとの通信")
struct CommunicationTests {
    let server = FakeServer()
    let store = MemoryLocalStore()
    let auth: AuthService
    let todos: TodoService

    init() async throws {
        let api = ApiClient(transport: server)
        auth = AuthService(api: api, store: store)
        todos = TodoService(api: api)
        try await auth.connect("http://localhost:8080")
    }

    @Test("接続できたら接続先を保存する")
    func savesServer() {
        #expect(store.serverURL == "http://localhost:8080")
    }

    @Test("接続できないときは status 0 の ApiError")
    func unreachable() async {
        server.reachable = false
        let error = await #expect(throws: ApiError.self) { try await auth.connect("http://localhost:9999") }
        #expect(error?.status == 0)
    }

    @Test("サインインすると認証情報を保存し、CSRF トークンを付けて登録できる")
    func loginAndCreate() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        #expect(store.email == "taro@example.com")
        #expect(store.password == "password1")

        try await todos.create(TodoRequest(title: "牛乳を買う", description: nil, completed: false))
        let list = try await todos.list()
        #expect(list.map(\.title) == ["牛乳を買う"])
        #expect(list.first?.description == nil)
        // サインインで CSRF トークンが作り直されるので、登録の前に取り直している
        let login = try #require(server.log.firstIndex(of: "POST /api/auth/login"))
        let create = try #require(server.log.firstIndex(of: "POST /api/todos"))
        #expect(server.log[login..<create].contains("GET /api/auth/me"))
    }

    @Test("TODO を更新・削除できる")
    func updateAndDelete() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        let created = try await todos.create(TodoRequest(title: "牛乳を買う", description: nil, completed: false))
        let updated = try await todos.update(
            created.id, TodoRequest(title: "牛乳を2本買う", description: "低脂肪", completed: true))
        #expect(updated.title == "牛乳を2本買う")
        let list = try await todos.list()
        #expect(list.map(\.title) == ["牛乳を2本買う"])
        #expect(list.first?.description == "低脂肪")
        #expect(list.first?.completed == true)

        try await todos.delete(created.id)
        #expect(try await todos.list().isEmpty)
    }

    @Test("確認コードで登録を完了すると、サインインして認証情報を保存する")
    func activate() async throws {
        _ = try await auth.register(email: "hanako@example.com")
        let code = try #require(server.sentCodes["hanako@example.com"])
        #expect(Validators.code(code) == nil)

        let error = await #expect(throws: ApiError.self) {
            try await auth.activate(
                email: "hanako@example.com", code: "999999", password: "password1", passwordConfirm: "password1")
        }
        #expect(error?.status == 400)
        #expect(store.password == nil)

        try await auth.activate(email: "hanako@example.com", code: code, password: "password1", passwordConfirm: "password1")
        #expect(auth.user?.email == "hanako@example.com")
        #expect(store.email == "hanako@example.com")
        #expect(store.password == "password1")
        try await todos.create(TodoRequest(title: "登録後の TODO", description: nil, completed: false))
    }

    @Test("サインインに失敗したら保存しない")
    func loginFailure() async {
        let error = await #expect(throws: ApiError.self) {
            try await auth.login(email: "taro@example.com", password: "wrong")
        }
        #expect(error?.message == "メールアドレスまたはパスワードが正しくありません")
        #expect(store.password == nil)
    }

    @Test("セッションが切れたら保存済みの認証情報でサインインし直して、やり直す")
    func reSignIn() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        server.expireSession()
        #expect(try await todos.list().isEmpty)
        #expect(auth.user?.email == "taro@example.com")
    }

    @Test("再サインインできなければ onSessionExpired を呼ぶ")
    func sessionExpired() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        var expired = false
        auth.onSessionExpired = { expired = true }
        server.passwords["taro@example.com"] = "changed99"
        server.expireSession()
        let error = await #expect(throws: ApiError.self) { try await todos.list() }
        #expect(error?.status == 401)
        #expect(expired)
        #expect(auth.user == nil)
        #expect(store.password == nil, "使えないパスワードは消す")
        #expect(store.email == "taro@example.com")
    }

    @Test("サインアウトするとパスワードだけを消す")
    func logout() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        await auth.logout()
        #expect(store.email == "taro@example.com")
        #expect(store.password == nil)
        #expect(await auth.autoSignIn() == .noCredentials)
    }

    @Test("別のサーバーに接続し直すと認証情報を消す")
    func otherServer() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        try await auth.connect("http://192.168.0.10:8080")
        #expect(store.email == nil)
        #expect(store.password == nil)
    }

    @Test("画像を添付・取得・削除できる（multipart で送り、一覧の imageIds に入る）")
    func images() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        let todo = try await todos.create(TodoRequest(title: "写真付き", description: nil, completed: false))
        #expect(todo.imageIds.isEmpty)

        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x01, 0x02, 0x0D, 0x0A])  // 本文に改行を含めても壊れない
        let first = try await todos.addImage(todoId: todo.id, data: jpeg)
        let second = try await todos.addImage(todoId: todo.id, data: Data([0x89, 0x50]), filename: "b.png")
        #expect(server.lastUpload?.filename == "b.png")
        #expect(server.lastUpload?.contentType == "image/png")
        #expect(server.images[first]?.data == jpeg)
        #expect(try await todos.list().first?.imageIds == [first, second])

        // 送った画像はキャッシュに入るので、取得してもサーバーには問い合わせない
        #expect(try await todos.image(todoId: todo.id, imageId: first) == jpeg)
        #expect(server.log.filter { $0.hasPrefix("GET /api/todos/\(todo.id)/images") }.isEmpty)

        try await todos.deleteImage(todoId: todo.id, imageId: first)
        #expect(try await todos.list().first?.imageIds == [second])
        let error = await #expect(throws: ApiError.self) { try await todos.image(todoId: todo.id, imageId: first) }
        #expect(error?.status == 404)
    }

    @Test("サーバーから画像を取得する（Accept は image/*）")
    func fetchImage() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        let todo = try await todos.create(TodoRequest(title: "写真付き", description: nil, completed: false))
        server.images[99] = (todo.id, Data([1, 2, 3]))
        #expect(try await todos.image(todoId: todo.id, imageId: 99) == Data([1, 2, 3]))
        #expect(try await todos.image(todoId: todo.id, imageId: 99) == Data([1, 2, 3]))
        #expect(server.log.filter { $0 == "GET /api/todos/\(todo.id)/images/99" }.count == 1, "2 回目はキャッシュ")
    }

    @Test("4 枚目はサーバーのエラーメッセージになる")
    func imageLimit() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        let todo = try await todos.create(TodoRequest(title: "写真付き", description: nil, completed: false))
        for _ in 0..<3 { try await todos.addImage(todoId: todo.id, data: Data([0xFF, 0xD8])) }
        let error = await #expect(throws: ApiError.self) {
            try await todos.addImage(todoId: todo.id, data: Data([0xFF, 0xD8]))
        }
        #expect(error?.message == "画像は 1 つの TODO に 3 枚まで添付できます")
    }

    @Test("TODO を削除すると画像も消える・imageIds が無い応答も読める")
    func deleteTodoWithImages() async throws {
        try await auth.login(email: "taro@example.com", password: "password1")
        let todo = try await todos.create(TodoRequest(title: "写真付き", description: nil, completed: false))
        try await todos.addImage(todoId: todo.id, data: Data([0xFF, 0xD8]))
        try await todos.delete(todo.id)
        #expect(server.images.isEmpty)

        let old = Data(#"{"id":1,"title":"a","description":null,"completed":false,"createdAt":"x","updatedAt":"y"}"#.utf8)
        #expect(try JSONDecoder().decode(Todo.self, from: old).imageIds == [])
    }
}
