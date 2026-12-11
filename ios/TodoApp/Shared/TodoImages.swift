import AVFoundation
import SwiftUI
import UIKit

// TODO の添付画像の表示部品（Flutter 版の shared/todo_images.dart と pages/image_viewer_page.dart に相当）

/// 表示する画像: サーバーに保存済みのものか、まだ送っていないものか
nonisolated enum TodoImageSource: Hashable {
    case server(todoId: Int, imageId: Int)
    case local(PickedPhoto)
}

/// 画像。サーバーの画像は読み込む間くるくるを出し、読めなければ壊れた画像のアイコンを出す。
/// `thumbnail` を指定すると、その大きさ（pt）に縮めて表示する（一覧で大きな画像をそのまま描かないため）
struct TodoImage: View {
    @Environment(AppModel.self) private var app

    let source: TodoImageSource
    var thumbnail: CGFloat?

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                if thumbnail != nil {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            } else if failed {
                Image(systemName: "photo.badge.exclamationmark")
                    .font(thumbnail == nil ? .largeTitle : .title3)
                    .foregroundStyle(Color.hint)
                    .accessibilityLabel("画像を読み込めませんでした")
            } else {
                ProgressView()
            }
        }
        .task(id: source) { await load() }
    }

    private func load() async {
        do {
            let data: Data
            switch source {
            case .server(let todoId, let imageId):
                data = try await app.todos.image(todoId: todoId, imageId: imageId)
            case .local(let photo):
                data = photo.data
            }
            guard let decoded = UIImage(data: data) else {
                failed = true
                return
            }
            if let thumbnail {
                let side = thumbnail * 3
                image = await decoded.byPreparingThumbnail(ofSize: CGSize(width: side, height: side)) ?? decoded
            } else {
                image = decoded
            }
        } catch {
            if !isCancellation(error) { failed = true }
        }
    }
}

/// 角丸のサムネイル。タップで `action`
struct PhotoThumbnail: View {
    let source: TodoImageSource
    var size: CGFloat = 64
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            TodoImage(source: source, thumbnail: size)
                .frame(width: size, height: size)
                .background(Color(hex: 0xEEEEEE))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint("画像を表示します")
    }
}

/// 画像を大きく表示する画面。ナビゲーションバーの削除ボタンで、確認してから `onDelete` を呼んで戻る。
/// ピンチで拡大、ダブルタップで元の大きさに戻す
struct ImageViewerPage: View {
    @Environment(\.dismiss) private var dismiss

    let source: TodoImageSource
    var title = "画像"
    let onDelete: () async throws -> Void

    @State private var confirming = false
    @State private var deleting = false
    @State private var error: String?
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            TodoImage(source: source)
                .tint(.white)
                .scaleEffect(scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(
                    MagnifyGesture()
                        .onChanged { scale = min(max(lastScale * $0.magnification, 1), 5) }
                        .onEnded { _ in lastScale = scale }
                )
                .onTapGesture(count: 2) {
                    withAnimation {
                        scale = 1
                        lastScale = 1
                    }
                }
            if let error {
                MessageBox(alert: error).padding(16)
            }
        }
        .appNavigationBar(title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if deleting {
                    ProgressView().tint(.white)
                } else {
                    Button {
                        confirming = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("削除")
                }
            }
        }
        .confirmDialog("この画像を削除しますか？", ok: "はい", cancel: "いいえ", isPresented: $confirming) {
            Task { await delete() }
        }
    }

    private func delete() async {
        deleting = true
        error = nil
        do {
            try await onDelete()
            dismiss()
        } catch {
            deleting = false
            if !isCancellation(error) { self.error = errorMessage(error) }
        }
    }
}

/// カメラ（UIImagePickerController）。撮影したら `onFinish(画像)`、キャンセルしたら `onFinish(nil)`
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    /// カメラを使えるか確かめる（許可をまだ聞いていなければ聞く）。使えなければ画面に出す理由を返す
    static func checkAvailable() async -> String? {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            return "この端末ではカメラを使えません。"
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return nil
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .video) ? nil : deniedMessage
        default:
            return deniedMessage
        }
    }

    private static let deniedMessage = "カメラへのアクセスが許可されていません。設定アプリで許可してください。"

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void

        init(onFinish: @escaping (UIImage?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(
            _ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
