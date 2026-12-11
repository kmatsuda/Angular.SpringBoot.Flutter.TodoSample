import PhotosUI
import SwiftUI

/// TODO の新規追加・編集画面（Flutter 版の TodoEditPage に相当）。
/// `todo` が nil なら新規追加、指定されていればその TODO の編集。
/// 保存・削除したら一覧へ戻る（一覧は表示し直すときに読み直す）。
/// 画像はカメラボタンからアルバム・カメラで追加し、サムネイルをタップすると表示・削除できる。
/// 画像の追加・削除は「保存」を押したときにサーバーへ反映する。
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

    // 画像
    /// サーバーに保存済みで、残す画像
    @State private var savedImages: [Int]
    /// サーバーに保存済みで、保存時に削除する画像
    @State private var removedImages: [Int] = []
    /// 保存時に送る画像
    @State private var newImages: [PickedPhoto] = []
    /// 新規追加で TODO は登録できたが画像を送れなかったときの、登録済みの ID（もう一度保存したら更新にする）
    @State private var createdId: Int?
    /// 選んだ写真を読み込み中
    @State private var picking = false
    @State private var choosingSource = false
    @State private var showingAlbum = false
    @State private var albumSelection: [PhotosPickerItem] = []
    @State private var showingCamera = false
    /// カメラを閉じたら、もう一度開く（撮れる枚数が残っている間）
    @State private var cameraContinues = false
    @State private var viewing: TodoImageSource?

    init(todo: Todo? = nil) {
        self.todo = todo
        _title = State(initialValue: todo?.title ?? "")
        _description = State(initialValue: todo?.description ?? "")
        _completed = State(initialValue: todo?.completed ?? false)
        _savedImages = State(initialValue: todo?.imageIds ?? [])
    }

    private var busy: Bool { saving || deleting }
    private var todoId: Int? { todo?.id ?? createdId }
    private var imageCount: Int { savedImages.count + newImages.count }
    private var remaining: Int { max(0, maxTodoImages - imageCount) }
    private var imagesChanged: Bool { !removedImages.isEmpty || !newImages.isEmpty }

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
                images
                HStack(alignment: .bottom, spacing: 8) {
                    PrimaryButton(label: "保存", busy: saving) { await save() }
                        .disabled(deleting || picking)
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
                    .disabled(saving || picking)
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
            // 新規追加のときはタイトルにすぐ入力できるようにする（画像の表示から戻ったときは除く）
            if todo == nil && imageCount == 0 && createdId == nil { titleFocused = true }
        }
        // 画像の追加: アルバムかカメラかを選ぶ
        .alert("画像を追加", isPresented: $choosingSource) {
            Button("アルバム") { showingAlbum = true }
            Button("カメラ") { Task { await openCamera() } }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("あと \(remaining) 枚追加できます。\nどちらから追加しますか？")
        }
        .photosPicker(
            isPresented: $showingAlbum, selection: $albumSelection, maxSelectionCount: max(1, remaining),
            selectionBehavior: .ordered, matching: .images, preferredItemEncoding: .compatible
        )
        .onChange(of: albumSelection) { _, items in
            guard !items.isEmpty else { return }
            albumSelection = []
            Task { await addFromAlbum(items) }
        }
        .fullScreenCover(isPresented: $showingCamera, onDismiss: reopenCamera) {
            CameraPicker { image in tookPhoto(image) }
                .ignoresSafeArea()
        }
        .navigationDestination(item: $viewing) { source in
            ImageViewerPage(source: source) { remove(source) }
        }
    }

    // MARK: - 画像

    private var images: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("画像 (\(imageCount) / \(maxTodoImages))").font(.subheadline).foregroundStyle(Color.hint)
            HStack(spacing: 8) {
                if let todoId {
                    ForEach(Array(savedImages.enumerated()), id: \.element) { index, imageId in
                        let source = TodoImageSource.server(todoId: todoId, imageId: imageId)
                        PhotoThumbnail(source: source, label: "画像 \(index + 1)") { open(source) }
                    }
                }
                ForEach(Array(newImages.enumerated()), id: \.element.id) { index, photo in
                    let source = TodoImageSource.local(photo)
                    PhotoThumbnail(source: source, label: "画像 \(savedImages.count + index + 1)（未保存）") {
                        open(source)
                    }
                }
                Button {
                    titleFocused = false
                    choosingSource = true
                } label: {
                    Group {
                        if picking {
                            ProgressView()
                        } else {
                            Image(systemName: "camera").font(.title2)
                        }
                    }
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.border))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(remaining == 0 ? Color.border : Color.hint)
                .disabled(busy || picking || remaining == 0)
                .accessibilityLabel("画像を追加")
            }
            if imagesChanged {
                Text("画像の追加・削除は「保存」で反映されます").font(.caption).foregroundStyle(Color.hint)
            }
        }
    }

    private func open(_ source: TodoImageSource) {
        if busy || picking { return }
        titleFocused = false
        viewing = source
    }

    /// 画像の表示画面で削除した。サーバーからは保存時に消す
    private func remove(_ source: TodoImageSource) {
        switch source {
        case .server(_, let imageId):
            savedImages.removeAll { $0 == imageId }
            removedImages.append(imageId)
        case .local(let photo):
            newImages.removeAll { $0.id == photo.id }
        }
    }

    /// アルバムで選んだ写真を読み込んで、送れる大きさの JPEG にする
    private func addFromAlbum(_ items: [PhotosPickerItem]) async {
        picking = true
        error = nil
        var failed = false
        for item in items.prefix(remaining) {
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                    let photo = await Self.process(data)
                else {
                    failed = true
                    continue
                }
                if remaining > 0 { newImages.append(photo) }
            } catch {
                failed = true
            }
        }
        picking = false
        if failed { self.error = "読み込めない写真がありました。別の写真を選んでください。" }
    }

    private nonisolated static func process(_ data: Data) async -> PickedPhoto? {
        await Task.detached(priority: .userInitiated) { PickedPhoto.make(from: data) }.value
    }

    private nonisolated static func process(_ image: UIImage) async -> PickedPhoto? {
        await Task.detached(priority: .userInitiated) { PickedPhoto.make(from: image) }.value
    }

    private func openCamera() async {
        error = nil
        if let reason = await CameraPicker.checkAvailable() {
            error = reason
            return
        }
        cameraContinues = false
        showingCamera = true
    }

    /// 1 枚撮ったら（キャンセルなら nil）カメラを閉じる。枚数が残っていれば閉じた後にもう一度開く
    private func tookPhoto(_ image: UIImage?) {
        if let image {
            cameraContinues = remaining > 1
            picking = true
            Task {
                if let photo = await Self.process(image), remaining > 0 {
                    newImages.append(photo)
                } else {
                    error = "撮影した写真を読み込めませんでした。"
                }
                picking = false
            }
        } else {
            cameraContinues = false
        }
        showingCamera = false
    }

    private func reopenCamera() {
        if cameraContinues {
            cameraContinues = false
            showingCamera = true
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
        var sendingImages = false
        do {
            let id: Int
            if let todoId {
                try await app.todos.update(todoId, request)
                id = todoId
            } else {
                id = try await app.todos.create(request).id
                createdId = id
            }
            // 画像の削除・追加。1 枚ずつ送り、送れたものは一覧から外す（失敗したらもう一度保存すれば続きを送る）
            sendingImages = true
            for imageId in removedImages {
                try await app.todos.deleteImage(todoId: id, imageId: imageId)
                removedImages.removeAll { $0 == imageId }
            }
            for photo in newImages {
                let imageId = try await app.todos.addImage(todoId: id, data: photo.data, filename: photo.filename)
                newImages.removeAll { $0.id == photo.id }
                savedImages.append(imageId)
            }
            dismiss()
        } catch {
            saving = false
            if isCancellation(error) { return }
            self.error = sendingImages
                ? "TODO は保存しましたが、画像を保存できませんでした: \(errorMessage(error))" : errorMessage(error)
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
