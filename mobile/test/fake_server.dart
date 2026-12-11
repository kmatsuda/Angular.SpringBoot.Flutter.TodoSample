import 'dart:convert';
import 'dart:io';

import 'package:todo_app/api/api_client.dart';

/// Spring Boot の動き（セッション Cookie・CSRF・401）をまねる偽のサーバー
class FakeServer implements HttpTransport {
  final Map<String, String> passwords = {'taro@example.com': 'password1'};
  final List<Map<String, dynamic>> todos = [];

  /// 添付画像（画像の id → 送られてきたファイルの中身）
  final Map<int, List<int>> images = {};
  int _imageCounter = 0;
  final List<String> log = [];

  /// 新規登録で「メールで送った」確認コード（メールアドレス → コード）
  final Map<String, String> sentCodes = {};
  bool reachable = true;

  String? _session;
  String? _sessionEmail;
  int _counter = 0;
  String _csrf = 'csrf-0';

  /// セッションの有効期限切れをまねる
  void expireSession() => _session = null;

  @override
  Future<RawResponse> send(
    String method,
    Uri uri, {
    required Map<String, String> headers,
    required Map<String, String> cookies,
    List<int>? body,
  }) async {
    if (!reachable) {
      throw const SocketException('Connection refused');
    }
    log.add('$method ${uri.path}');
    final signedIn = _session != null && cookies['JSESSIONID'] == _session;
    final contentType = headers['Content-Type'] ?? '';
    final json = body != null && contentType.startsWith('application/json')
        ? jsonDecode(utf8.decode(body)) as Map<String, dynamic>
        : null;
    final setCookies = <Cookie>[];
    RawResponse respond(int status, [Object? data]) {
      return RawResponse(status, data == null ? '' : jsonEncode(data), setCookies);
    }

    RawResponse respondBytes(List<int> bytes) => RawResponse(200, '', setCookies, bytes);

    // CSRF トークンが無い・違うときは発行する
    if (cookies['XSRF-TOKEN'] != _csrf) {
      setCookies.add(Cookie('XSRF-TOKEN', _csrf));
    }
    if (method != 'GET' && headers['X-XSRF-TOKEN'] != _csrf) {
      return respond(403);
    }

    switch ((method, uri.path)) {
      case ('GET', '/api/auth/me'):
        return signedIn ? respond(200, {'id': 1, 'email': _sessionEmail}) : respond(204);
      case ('POST', '/api/auth/login'):
        final email = json!['email'] as String;
        if (passwords[email] != json['password']) {
          return respond(401, {
            'errors': ['メールアドレスまたはパスワードが正しくありません'],
          });
        }
        _session = 'session-${++_counter}';
        _sessionEmail = email;
        _csrf = 'csrf-$_counter';
        setCookies
          ..clear()
          ..add(Cookie('JSESSIONID', _session!))
          ..add(Cookie('XSRF-TOKEN', '')..maxAge = 0);
        return respond(200, {'id': 1, 'email': email});
      case ('POST', '/api/auth/register'):
        sentCodes[json!['email'] as String] = '0${123456 + sentCodes.length}'.substring(0, 6);
        return respond(202, {'message': '確認コードをメールで送信しました。'});
      case ('POST', '/api/auth/activate'):
        final email = json!['email'] as String;
        if (sentCodes[email] != json['code']) {
          return respond(400, {
            'errors': ['確認コードが正しくないか、有効期限が切れています。'],
          });
        }
        sentCodes.remove(email);
        passwords[email] = json['password'] as String;
        _session = 'session-${++_counter}';
        _sessionEmail = email;
        _csrf = 'csrf-$_counter';
        setCookies
          ..clear()
          ..add(Cookie('JSESSIONID', _session!))
          ..add(Cookie('XSRF-TOKEN', '')..maxAge = 0);
        return respond(200, {'id': 2, 'email': email});
      case ('POST', '/api/auth/logout'):
        _session = null;
        return respond(204);
    }
    if (!signedIn) {
      return respond(401);
    }
    switch ((method, uri.path)) {
      case ('GET', '/api/todos'):
        return respond(200, todos.reversed.toList());
      case ('POST', '/api/todos'):
        final todo = {
          'id': todos.length + 1,
          'title': json!['title'],
          'description': json['description'],
          'completed': json['completed'] ?? false,
          'createdAt': '2026-12-09T10:00:00',
          'updatedAt': '2026-12-09T10:00:00',
          'imageIds': <int>[],
        };
        todos.add(todo);
        return respond(201, todo);
    }
    final item = RegExp(r'^/api/todos/(\d+)$').firstMatch(uri.path);
    if (item != null) {
      final id = int.parse(item.group(1)!);
      final index = todos.indexWhere((t) => t['id'] == id);
      if (index < 0) return respond(404);
      switch (method) {
        case 'PUT':
          todos[index] = {
            ...todos[index],
            'title': json!['title'],
            'description': json['description'],
            'completed': json['completed'] ?? false,
            'updatedAt': '2026-12-09T11:00:00',
          };
          return respond(200, todos[index]);
        case 'DELETE':
          for (final imageId in todos[index]['imageIds'] as List<int>) {
            images.remove(imageId);
          }
          todos.removeAt(index);
          return respond(204);
      }
    }
    // 画像: POST /api/todos/{id}/images、GET・DELETE /api/todos/{id}/images/{imageId}
    final image = RegExp(r'^/api/todos/(\d+)/images(?:/(\d+))?$').firstMatch(uri.path);
    if (image != null) {
      final todoId = int.parse(image.group(1)!);
      final todo = todos.where((t) => t['id'] == todoId).firstOrNull;
      if (todo == null) return respond(404);
      final imageIds = todo['imageIds'] as List<int>;
      final imageId = image.group(2) == null ? null : int.parse(image.group(2)!);
      switch ((method, imageId)) {
        case ('POST', null):
          if (!contentType.startsWith('multipart/form-data') || body == null) return respond(400);
          if (imageIds.length >= 3) {
            return respond(400, {
              'errors': ['画像は 1 つの TODO に 3 枚まで添付できます'],
            });
          }
          final id = ++_imageCounter;
          images[id] = _filePart(body);
          imageIds.add(id);
          return respond(201, {'id': id});
        case ('GET', final int id) when imageIds.contains(id):
          return respondBytes(images[id]!);
        case ('DELETE', final int id) when imageIds.contains(id):
          imageIds.remove(id);
          images.remove(id);
          return respond(204);
      }
    }
    return respond(404);
  }

  /// multipart/form-data の本文から、ファイルの中身を取り出す（ヘッダーの後ろから、最後の区切りの前まで）
  static List<int> _filePart(List<int> body) {
    var start = 0;
    for (var i = 0; i + 3 < body.length; i++) {
      if (body[i] == 13 && body[i + 1] == 10 && body[i + 2] == 13 && body[i + 3] == 10) {
        start = i + 4;
        break;
      }
    }
    var end = body.length;
    for (var i = body.length - 4; i > start; i--) {
      if (body[i] == 13 && body[i + 1] == 10 && body[i + 2] == 45 && body[i + 3] == 45) {
        end = i;
        break;
      }
    }
    return body.sublist(start, end);
  }
}
