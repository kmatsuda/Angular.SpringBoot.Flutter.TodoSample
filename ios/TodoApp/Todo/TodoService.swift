import Foundation

/// サーバーから返される TODO
nonisolated struct Todo: Decodable, Identifiable, Equatable {
    let id: Int
    let title: String
    let description: String?
    let completed: Bool
    /// サーバーの LocalDateTime（例: 2026-12-09T10:00:00）。端末のタイムゾーンの日時として扱う
    let createdAt: String
    let updatedAt: String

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

/// Spring Boot の /api/todos を呼び出す
final class TodoService {
    private let api: ApiClient
    private static let base = "/api/todos"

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
}
