import UIKit

/// 選んだ・撮った写真（まだサーバーに送っていないもの）
nonisolated struct PickedPhoto: Identifiable, Hashable {
    let id = UUID()
    /// 送る中身（JPEG）
    let data: Data
    var filename = "photo.jpg"

    /// 長辺 `maxSide` px 以下に縮めた JPEG にする（Flutter 版と同じ 1600px・品質 85）。
    /// HEIC など iOS が読める形式なら何でもよい。読めなければ nil
    static func make(from data: Data, maxSide: CGFloat = 1600, quality: CGFloat = 0.85) -> PickedPhoto? {
        guard let image = UIImage(data: data) else { return nil }
        return make(from: image, maxSide: maxSide, quality: quality)
    }

    static func make(from image: UIImage, maxSide: CGFloat = 1600, quality: CGFloat = 0.85) -> PickedPhoto? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        // 向き（EXIF の回転）も反映して描き直す
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        guard let jpeg = resized.jpegData(compressionQuality: quality) else { return nil }
        return PickedPhoto(data: jpeg)
    }

    static func == (lhs: PickedPhoto, rhs: PickedPhoto) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
