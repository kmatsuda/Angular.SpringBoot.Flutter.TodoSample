import '../api/api_client.dart';

/// サーバーから返される TODO
class Todo {
  const Todo({
    required this.id,
    required this.title,
    required this.description,
    required this.completed,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Todo.fromJson(Map<String, dynamic> json) => Todo(
    id: (json['id'] as num).toInt(),
    title: json['title'] as String,
    description: json['description'] as String?,
    completed: json['completed'] as bool,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  final int id;
  final String title;
  final String? description;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// 登録・更新時に送る内容
class TodoRequest {
  const TodoRequest({required this.title, required this.description, required this.completed});

  final String title;
  final String? description;
  final bool completed;

  Map<String, dynamic> toJson() => {'title': title, 'description': description, 'completed': completed};
}

/// Spring Boot の /api/todos を呼び出す
class TodoService {
  TodoService(this._api);

  final ApiClient _api;
  static const _base = '/api/todos';

  Future<List<Todo>> list() async {
    final json = await _api.get(_base) as List;
    return json.map((e) => Todo.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Todo> get(int id) async => Todo.fromJson(await _api.get('$_base/$id'));

  Future<Todo> create(TodoRequest request) async => Todo.fromJson(await _api.post(_base, request.toJson()));

  Future<Todo> update(int id, TodoRequest request) async =>
      Todo.fromJson(await _api.put('$_base/$id', request.toJson()));

  Future<void> delete(int id) => _api.delete('$_base/$id');
}
