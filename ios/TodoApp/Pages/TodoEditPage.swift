import SwiftUI

/// TODO の新規追加・編集画面（Flutter 版の TodoEditPage に相当）。
/// `todo` が nil なら新規追加、指定されていればその TODO の編集。
/// 保存・削除したら一覧へ戻る（一覧は表示し直すときに読み直す）。
struct TodoEditPage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    let todo: Todo?

    @State private var title: String
    @State private var description: String
    @State private var completed: Bool
    @State private var error: String?
    @State private var saving = false
    @State private var deleting = false
    @State private var submitted = false
    @State private var confirmingCancel = false
    @State private var confirmingDelete = false
    @FocusState private var titleFocused: Bool

    init(todo: Todo? = nil) {
        self.todo = todo
        _title = State(initialValue: todo?.title ?? "")
        _description = State(initialValue: todo?.description ?? "")
        _completed = State(initialValue: todo?.completed ?? false)
    }

    private var busy: Bool { saving || deleting }

    var body: some View {
        PageBody(maxWidth: 960) {
            if let error { MessageBox(alert: error) }
            SectionCard(title: todo.map { "編集 (ID: \($0.id))" } ?? "新規追加") {
                FormField(
                    label: "タイトル *", text: $title, hint: "例: 牛乳を買う", autocorrect: true,
                    showErrors: submitted, validate: Validators.todoTitle
                )
                .focused($titleFocused)
                FormField(
                    label: "説明", text: $description, hint: "任意", lines: 3...6, autocorrect: true,
                    showErrors: submitted, validate: Validators.todoDescription)
                CheckboxRow(label: "完了", isOn: $completed)
                HStack(alignment: .bottom, spacing: 8) {
                    PrimaryButton(label: "保存", busy: saving) { await save() }
                        .disabled(deleting)
                    Button {
                        cancel()
                    } label: {
                        Text("キャンセル").frame(minHeight: 32)
                    }
                    .buttonStyle(.bordered)
                    .disabled(busy)
                }
            }
            if todo != nil {
                PrimaryButton(label: "削除", busy: deleting, danger: true) { confirmingDelete = true }
                    .disabled(saving)
            }
        }
        .appNavigationBar(todo == nil ? "TODO 新規追加" : "TODO 編集")
        // 戻るボタンを隠して、スワイプで戻る操作も止める（戻るときは必ずキャンセルの確認を通す）
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    cancel()
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("キャンセル")
                .disabled(busy)
            }
        }
        .confirmDialog(
            "保存せずに一覧に戻りますか？", detail: "入力した内容は破棄されます。", ok: "破棄して戻る",
            isPresented: $confirmingCancel
        ) {
            dismiss()
        }
        .confirmDialog("「\(todo?.title ?? "")」を削除しますか？", ok: "削除", isPresented: $confirmingDelete) {
            Task { await remove() }
        }
        .onAppear {
            // 新規追加のときはタイトルにすぐ入力できるようにする
            if todo == nil { titleFocused = true }
        }
    }

    // MARK: - 操作

    /// Create / Update: 保存して一覧へ戻る
    private func save() async {
        submitted = true
        guard Validators.todoTitle(title) == nil, Validators.todoDescription(description) == nil else { return }
        let request = TodoRequest(title: title, description: description.isEmpty ? nil : description, completed: completed)
        saving = true
        error = nil
        do {
            if let todo {
                try await app.todos.update(todo.id, request)
            } else {
                try await app.todos.create(request)
            }
            dismiss()
        } catch {
            saving = false
            handle(error)
        }
    }

    /// キャンセル: 保存しなくてよいか確認して一覧へ戻る
    private func cancel() {
        if busy { return }
        titleFocused = false
        confirmingCancel = true
    }

    /// Delete: 削除して一覧へ戻る（確認はアラートで済んでいる）
    private func remove() async {
        guard let todo else { return }
        deleting = true
        error = nil
        do {
            try await app.todos.delete(todo.id)
            dismiss()
        } catch {
            deleting = false
            handle(error)
        }
    }

    private func handle(_ error: Error) {
        if isCancellation(error) { return }
        self.error = errorMessage(error)
    }
}
