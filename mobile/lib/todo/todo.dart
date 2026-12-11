import 'dart:typed_data';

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
    this.imageIds = const [],
  });

  factory Todo.fromJson(Map<String, dynamic> json) => Todo(
    id: (json['id'] as num).toInt(),
    title: json['title'] as String,
    description: json['description'] as String?,
    completed: json['completed'] as bool,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    imageIds: [for (final id in (json['imageIds'] as List?) ?? const []) (id as num).toInt()],
  );

  final int id;
  final String title;
  final String? description;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// 添付画像の id（古い順）
  final List<int> imageIds;
}

/// 1 つの TODO に添付できる画像の数（サーバーの TodoImageService.MAX_IMAGES と同じ）
const maxTodoImages = 3;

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

  // ---------------------------------------------------------------- 画像

  /// 読み込んだ画像（画像の id → 中身）。画像は id ごとに変わらないので、古いものから捨てるだけでよい
  final _images = <int, Uint8List>{}; // 追加した順を保つ（LinkedHashMap）
  static const _maxCachedImages = 30;

  /// 画像を読み込む（読み込み済みならそれを返す）
  Future<Uint8List> image(int todoId, int imageId) async {
    final cached = _images.remove(imageId);
    if (cached != null) {
      return _images[imageId] = cached; // 最近使ったものとして後ろに付け直す
    }
    final bytes = await _api.getBytes('$_base/$todoId/images/$imageId', accept: 'image/*');
    _images[imageId] = bytes;
    while (_images.length > _maxCachedImages) {
      _images.remove(_images.keys.first);
    }
    return bytes;
  }

  /// 画像を追加して、その id を返す
  Future<int> addImage(int todoId, Uint8List bytes, {String filename = 'photo.jpg'}) async {
    final json = await _api.postFile(
      '$_base/$todoId/images',
      field: 'file',
      filename: filename,
      contentType: _contentType(filename),
      bytes: bytes,
    );
    final id = ((json as Map<String, dynamic>)['id'] as num).toInt();
    _images[id] = bytes;
    return id;
  }

  Future<void> deleteImage(int todoId, int imageId) async {
    await _api.delete('$_base/$todoId/images/$imageId');
    _images.remove(imageId);
  }

  /// 送信時の申告用（サーバーは中身で種類を判定する）
  static String _contentType(String filename) => switch (filename.split('.').last.toLowerCase()) {
    'png' => 'image/png',
    'heic' || 'heif' => 'image/heic',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    _ => 'image/jpeg',
  };
}
