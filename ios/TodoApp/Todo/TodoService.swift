import Foundation

/// サーバーから返される TODO
nonisolated struct Todo: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let description: String?
    let completed: Bool
    /// サーバーの LocalDateTime（例: 2026-12-09T10:00:00）。端末のタイムゾーンの日時として扱う
    let createdAt: String
    let updatedAt: String
    /// 添付画像の ID（古い順。最大 `maxTodoImages` 枚）
    let imageIds: [Int]

    init(
        id: Int, title: String, description: String?, completed: Bool, createdAt: String, updatedAt: String,
        imageIds: [Int] = []
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.completed = completed
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.imageIds = imageIds
    }

    // 画像に対応する前のサーバーは imageIds を返さないので、無ければ空にする
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        completed = try container.decode(Bool.self, forKey: .completed)
        createdAt = try container.decode(String.self, forKey: .createdAt)
        updatedAt = try container.decode(String.self, forKey: .updatedAt)
        imageIds = try container.decodeIfPresent([Int].self, forKey: .imageIds) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, description, completed, createdAt, updatedAt, imageIds
    }

    /// 一覧に表示する更新日時（yyyy/MM/dd HH:mm）
    var updatedAtText: String {
        Self.display(updatedAt)
    }

    static func display(_ value: String) -> String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.timeZone = .current
        let trimmed = String(value.prefix(19))  // 小数秒を除く
        parser.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        guard let date = parser.date(from: trimmed) else { return value }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy/MM/dd HH:mm"
        return formatter.string(from: date)
    }
}

/// 登録・更新時に送る内容
nonisolated struct TodoRequest: Encodable, Equatable {
    let title: String
    let description: String?
    let completed: Bool

    // description が nil のときも "description": null を送る（Flutter・Angular 版と同じ）
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(description, forKey: .description)
        try container.encode(completed, forKey: .completed)
    }

    private enum CodingKeys: String, CodingKey {
        case title, description, completed
    }
}

/// 1 つの TODO に添付できる画像の枚数（サーバーと同じ）
let maxTodoImages = 3

/// Spring Boot の /api/todos を呼び出す
final class TodoService {
    private let api: ApiClient
    private static let base = "/api/todos"

    /// 取得した画像（画像 ID → 中身）。画像は変更されないので、削除されるまで使い回す
    private var imageCache: [Int: Data] = [:]
    private var imageCacheOrder: [Int] = []
    private static let imageCacheLimit = 30

    init(api: ApiClient) {
        self.api = api
    }

    func list() async throws -> [Todo] {
        try await api.request("GET", Self.base)
    }

    func get(_ id: Int) async throws -> Todo {
        try await api.request("GET", "\(Self.base)/\(id)")
    }

    @discardableResult
    func create(_ request: TodoRequest) async throws -> Todo {
        try await api.request("POST", Self.base, body: request)
    }

    @discardableResult
    func update(_ id: Int, _ request: TodoRequest) async throws -> Todo {
        try await api.request("PUT", "\(Self.base)/\(id)", body: request)
    }

    func delete(_ id: Int) async throws {
        try await api.requestNoContent("DELETE", "\(Self.base)/\(id)")
    }

    // MARK: - 画像

    /// 添付画像の中身
    func image(todoId: Int, imageId: Int) async throws -> Data {
        if let cached = imageCache[imageId] { return cached }
        let data = try await api.requestData("\(Self.base)/\(todoId)/images/\(imageId)")
        imageCache[imageId] = data
        imageCacheOrder.append(imageId)
        if imageCacheOrder.count > Self.imageCacheLimit {
            imageCache[imageCacheOrder.removeFirst()] = nil
        }
        return data
    }

    private struct Created: Decodable {
        let id: Int
    }

    /// 画像を添付する。新しい画像の ID を返す
    @discardableResult
    func addImage(todoId: Int, data: Data, filename: String = "photo.jpg") async throws -> Int {
        let created: Created = try await api.upload(
            "\(Self.base)/\(todoId)/images", field: "file", filename: filename,
            contentType: Self.contentType(filename), data: data)
        imageCache[created.id] = data
        imageCacheOrder.append(created.id)
        return created.id
    }

    /// 添付画像を削除する
    func deleteImage(todoId: Int, imageId: Int) async throws {
        try await api.requestNoContent("DELETE", "\(Self.base)/\(todoId)/images/\(imageId)")
        imageCache[imageId] = nil
        imageCacheOrder.removeAll { $0 == imageId }
    }

    static func contentType(_ filename: String) -> String {
        switch (filename as NSString).pathExtension.lowercased() {
        case "png": "image/png"
        case "heic", "heif": "image/heic"
        case "webp": "image/webp"
        case "gif": "image/gif"
        default: "image/jpeg"
        }
    }
}
