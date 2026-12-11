import SwiftUI

/// TODO 一覧画面（サインイン中ユーザーの TODO だけを表示する）。
/// 新規追加はナビゲーションバーの ＋、編集・削除は行をタップして開く TodoEditPage で行う。
/// 画像付きの TODO にはサムネイルを出し、タップすると画像を表示する（そこで削除するとすぐサーバーから消す）。
struct TodosPage: View {
    @Environment(AppModel.self) private var app

    @State private var todos: [Todo] = []
    @State private var error: String?
    @State private var loading = false
    @State private var viewing: TodoImageSource?

    var body: some View {
        PageBody(maxWidth: 960, subtitle: Text("SwiftUI + Spring Boot + SQLite CRUD サンプル")) {
            if let error { MessageBox(alert: error) }
            list
        }
        .refreshable { await load() }
        .signedInMenu(title: "TODO 管理", current: .todos)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    app.push(.todoEdit())
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("新規追加")
            }
        }
        // 最初の表示と、編集画面・画像の表示から戻ったときに読み直す
        .task { await load() }
        .navigationDestination(item: $viewing) { source in
            ImageViewerPage(source: source) {
                if case .server(let todoId, let imageId) = source {
                    try await app.todos.deleteImage(todoId: todoId, imageId: imageId)
                }
            }
        }
    }

    // MARK: - 一覧

    private var list: some View {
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
                Text("データがありません\n右上の ＋ から追加できます")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color(hex: 0x999999))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(todos) { todo in
                        item(todo)
                    }
                }
            }
        }
    }

    private func item(_ todo: Todo) -> some View {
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

            VStack(alignment: .leading, spacing: 8) {
                row(todo)
                if !todo.imageIds.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(Array(todo.imageIds.enumerated()), id: \.element) { index, imageId in
                            let source = TodoImageSource.server(todoId: todo.id, imageId: imageId)
                            PhotoThumbnail(source: source, size: 56, label: "「\(todo.title)」の画像 \(index + 1)") {
                                viewing = source
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .overlay(alignment: .bottom) { Divider() }
    }

    /// 行をタップすると編集画面へ
    private func row(_ todo: Todo) -> some View {
        Button {
            app.push(.todoEdit(todo))
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(todo.title)
                        .fontWeight(.semibold)
                        .strikethrough(todo.completed)
                        .foregroundStyle(todo.completed ? Color(hex: 0x999999) : .primary)
                    if let description = todo.description, !description.isEmpty {
                        Text(description).foregroundStyle(.primary)
                    }
                    Text("ID: \(todo.id)　更新: \(todo.updatedAtText)")
                        .font(.caption)
                        .foregroundStyle(Color.hint)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.hint)
                    .frame(maxHeight: .infinity)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("編集画面を開きます")
    }

    // MARK: - 操作

    /// Read: 一覧取得
    private func load() async {
        loading = true
        do {
            todos = try await app.todos.list()
            error = nil
            loading = false
        } catch {
            handle(error)
        }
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

    private func handle(_ error: Error) {
        loading = false
        if isCancellation(error) { return }
        self.error = errorMessage(error)
    }
}
