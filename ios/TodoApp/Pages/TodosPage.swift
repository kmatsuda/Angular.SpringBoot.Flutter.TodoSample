import SwiftUI

/// TODO 画面（サインイン中ユーザーの TODO だけを表示・編集する）。
/// Angular 版と同じく、上に登録・編集フォーム、下に一覧を置く。
struct TodosPage: View {
    @Environment(AppModel.self) private var app

    @State private var todos: [Todo] = []
    @State private var title = ""
    @State private var description = ""
    @State private var completed = false
    /// 編集中の TODO の id（nil のときは新規登録モード）
    @State private var editingID: Int?
    @State private var error: String?
    @State private var loading = false
    @State private var saving = false
    @State private var submitted = false
    /// 入力欄を作り直して「入力済み」の状態を消すため
    @State private var formID = 0
    @State private var deleting: Todo?

    var body: some View {
        ScrollViewReader { proxy in
            PageBody(maxWidth: 960, subtitle: Text("SwiftUI + Spring Boot + SQLite CRUD サンプル")) {
                Color.clear.frame(height: 0).id("top")
                if let error { MessageBox(alert: error) }
                form
                list(proxy)
            }
            .refreshable { await load() }
        }
        .signedInMenu(title: "TODO 管理", current: .todos)
        .task { await load() }
        .confirmDialog(
            "「\(deleting?.title ?? "")」を削除しますか？", ok: "削除",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
        ) {
            if let todo = deleting { Task { await remove(todo) } }
        }
    }

    // MARK: - フォーム

    private var form: some View {
        SectionCard(title: editingID.map { "編集 (ID: \($0))" } ?? "新規登録") {
            Group {
                FormField(
                    label: "タイトル *", text: $title, hint: "例: 牛乳を買う", autocorrect: true,
                    showErrors: submitted, validate: Validators.todoTitle)
                FormField(
                    label: "説明", text: $description, hint: "任意", lines: 3...6, autocorrect: true,
                    showErrors: submitted, validate: Validators.todoDescription)
            }
            .id(formID)
            CheckboxRow(label: "完了", isOn: $completed)
            HStack(alignment: .bottom, spacing: 8) {
                PrimaryButton(label: editingID == nil ? "登録" : "更新", busy: saving) { await save() }
                if editingID != nil {
                    Button {
                        cancelEdit()
                    } label: {
                        Text("キャンセル").frame(minHeight: 32)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: - 一覧

    private func list(_ proxy: ScrollViewProxy) -> some View {
        SectionCard {
            HStack {
                Text("一覧 (\(todos.count) 件)").font(.headline)
                Spacer()
                Button("再読み込み") { Task { await load() } }
                    .buttonStyle(.bordered)
            }
            if loading && todos.isEmpty {
                Text("読み込み中...").padding(.vertical, 16)
            } else if todos.isEmpty {
                Text("データがありません")
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(todos) { todo in
                        item(todo, proxy)
                    }
                }
            }
        }
    }

    private func item(_ todo: Todo, _ proxy: ScrollViewProxy) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Button {
                Task { await toggleCompleted(todo) }
            } label: {
                Image(systemName: todo.completed ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(todo.completed ? Color.accentColor : Color.hint)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("「\(todo.title)」を完了にする")
            .accessibilityAddTraits(todo.completed ? .isSelected : [])

            VStack(alignment: .leading, spacing: 4) {
                Text(todo.title)
                    .fontWeight(.semibold)
                    .strikethrough(todo.completed)
                    .foregroundStyle(todo.completed ? Color(hex: 0x999999) : .primary)
                if let description = todo.description, !description.isEmpty {
                    Text(description)
                }
                Text("ID: \(todo.id)　更新: \(todo.updatedAtText)")
                    .font(.caption)
                    .foregroundStyle(Color.hint)
                HStack(spacing: 16) {
                    Button("編集") { startEdit(todo, proxy) }
                    Button("削除", role: .destructive) { deleting = todo }
                        .tint(Color.danger)
                }
                .font(.callout)
                .buttonStyle(.borderless)
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(todo.id == editingID ? Color(hex: 0xFFF8E1) : .clear)
        .overlay(alignment: .bottom) { Divider() }
    }

    // MARK: - 操作

    /// Read: 一覧取得
    private func load() async {
        loading = true
        do {
            todos = try await app.todos.list()
            loading = false
        } catch {
            handle(error)
        }
    }

    /// Create / Update: フォーム送信
    private func save() async {
        submitted = true
        guard Validators.todoTitle(title) == nil, Validators.todoDescription(description) == nil else { return }
        let request = TodoRequest(title: title, description: description.isEmpty ? nil : description, completed: completed)
        saving = true
        do {
            if let id = editingID {
                try await app.todos.update(id, request)
            } else {
                try await app.todos.create(request)
            }
            saving = false
            cancelEdit()
            await load()
        } catch {
            saving = false
            handle(error)
        }
    }

    private func startEdit(_ todo: Todo, _ proxy: ScrollViewProxy) {
        editingID = todo.id
        title = todo.title
        description = todo.description ?? ""
        completed = todo.completed
        withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo("top", anchor: .top) }
    }

    private func cancelEdit() {
        editingID = nil
        title = ""
        description = ""
        completed = false
        error = nil
        submitted = false
        formID += 1
    }

    /// Update: 完了チェックの切り替え
    private func toggleCompleted(_ todo: Todo) async {
        do {
            try await app.todos.update(
                todo.id, TodoRequest(title: todo.title, description: todo.description, completed: !todo.completed))
            await load()
        } catch {
            handle(error)
        }
    }

    /// Delete: 削除
    private func remove(_ todo: Todo) async {
        do {
            try await app.todos.delete(todo.id)
            if editingID == todo.id { cancelEdit() }
            await load()
        } catch {
            handle(error)
        }
    }

    private func handle(_ error: Error) {
        loading = false
        if isCancellation(error) { return }
        self.error = errorMessage(error)
    }
}
