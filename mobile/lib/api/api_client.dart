import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// API 呼び出しの失敗。[status] が 0 のときはサーバーに接続できなかったことを表す。
class ApiException implements Exception {
  ApiException(this.status, this.message);

  final int status;

  /// 画面にそのまま表示できるメッセージ
  final String message;

  @override
  String toString() => 'ApiException($status): $message';
}

/// サーバーからの応答（[HttpTransport] が返す生の内容）
class RawResponse {
  RawResponse(this.status, this.body, [this.cookies = const []]);

  final int status;
  final String body;
  final List<Cookie> cookies;
}

/// HTTP の送受信。テストでは偽物に差し替える。
abstract class HttpTransport {
  Future<RawResponse> send(
    String method,
    Uri uri, {
    required Map<String, String> headers,
    required Map<String, String> cookies,
    String? body,
  });
}

/// dart:io の HttpClient による送受信
class IoHttpTransport implements HttpTransport {
  final HttpClient _client = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  @override
  Future<RawResponse> send(
    String method,
    Uri uri, {
    required Map<String, String> headers,
    required Map<String, String> cookies,
    String? body,
  }) async {
    final request = await _client.openUrl(method, uri);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    cookies.forEach((name, value) => request.cookies.add(Cookie(name, value)));
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 20));
    final text = await response.transform(utf8.decoder).join();
    List<Cookie> received;
    try {
      received = response.cookies;
    } on Object {
      received = const [];
    }
    return RawResponse(response.statusCode, text, received);
  }
}

/// Spring Boot の REST API を直接呼び出すクライアント。
///
/// - サインイン状態はサーバーのセッション（JSESSIONID Cookie）で管理されるため、Cookie をメモリ上に保持して送り返す。
/// - CSRF 対策: サーバーが発行する XSRF-TOKEN Cookie の値を、POST / PUT / DELETE の X-XSRF-TOKEN ヘッダーに付ける
///   （Angular の HttpClient が自動で行っていることを自前で行う）。
/// - セッション切れ（401）のときは [onUnauthorized]（保存済みの認証情報で再サインイン）を呼び、成功したら 1 回だけやり直す。
class ApiClient {
  ApiClient(this._transport);

  static const _csrfCookie = 'XSRF-TOKEN';
  static const _csrfHeader = 'X-XSRF-TOKEN';

  final HttpTransport _transport;
  final Map<String, String> _cookies = {};
  String? _baseUrl;

  /// 401 を受け取ったときに呼ぶ。再サインインできたら true を返す。
  Future<bool> Function()? onUnauthorized;

  /// 接続先サーバー（例: http://localhost:8080）
  String? get baseUrl => _baseUrl;

  /// 接続先を変える。前のサーバーの Cookie は捨てる。
  set baseUrl(String? url) {
    _baseUrl = url;
    _cookies.clear();
  }

  /// セッションと CSRF トークンを捨てる（サインアウト後など）
  void clearCookies() => _cookies.clear();

  Future<dynamic> get(String path) => _request('GET', path);

  Future<dynamic> post(String path, [Object? body]) => _request('POST', path, body: body);

  Future<dynamic> put(String path, [Object? body]) => _request('PUT', path, body: body);

  Future<dynamic> delete(String path) => _request('DELETE', path);

  Future<dynamic> _request(String method, String path, {Object? body, bool retry = true}) async {
    final changesData = method != 'GET';
    if (changesData && !_cookies.containsKey(_csrfCookie)) {
      await _fetchCsrfToken();
    }
    final response = await _send(method, path, body);

    // CSRF トークンが古い（サインイン・サインアウトで作り直された）ときは取り直して 1 回だけやり直す
    if (response.status == 403 && changesData && retry) {
      await _fetchCsrfToken();
      return _request(method, path, body: body, retry: false);
    }
    // セッション切れ。/api/auth/* の 401（サインイン失敗など）は各画面で表示する
    if (response.status == 401 && retry && !path.startsWith('/api/auth/') && onUnauthorized != null) {
      if (await onUnauthorized!()) {
        return _request(method, path, body: body, retry: false);
      }
    }
    if (response.status >= 200 && response.status < 300) {
      if (response.body.isEmpty) {
        return null;
      }
      try {
        return jsonDecode(response.body);
      } on FormatException {
        throw ApiException(response.status, 'サーバーの応答を読み取れませんでした。接続先が TODO アプリのサーバーか確認してください。');
      }
    }
    throw ApiException(response.status, _errorMessage(response));
  }

  /// /api/auth/me を呼ぶと、サーバーが XSRF-TOKEN Cookie を発行する
  Future<void> _fetchCsrfToken() => _send('GET', '/api/auth/me', null);

  Future<RawResponse> _send(String method, String path, Object? body) async {
    final base = _baseUrl;
    if (base == null) {
      throw ApiException(0, '接続先サーバーが設定されていません。');
    }
    final headers = <String, String>{'Accept': 'application/json'};
    final csrf = _cookies[_csrfCookie];
    if (method != 'GET' && csrf != null) {
      headers[_csrfHeader] = csrf;
    }
    final RawResponse response;
    try {
      response = await _transport.send(
        method,
        Uri.parse('$base$path'),
        headers: headers,
        cookies: Map.of(_cookies),
        body: body == null ? null : jsonEncode(body),
      );
    } on Object catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(0, 'サーバー（$base）に接続できません。Spring Boot が起動しているか、接続先の設定を確認してください。');
    }
    _storeCookies(response.cookies);
    return response;
  }

  void _storeCookies(List<Cookie> cookies) {
    for (final cookie in cookies) {
      final expired = cookie.maxAge == 0 || (cookie.expires != null && cookie.expires!.isBefore(DateTime.now()));
      if (cookie.value.isEmpty || expired) {
        _cookies.remove(cookie.name);
      } else {
        _cookies[cookie.name] = cookie.value;
      }
    }
  }

  /// エラー応答（{"errors": [...]}）を画面表示用の文字列にする
  String _errorMessage(RawResponse response) {
    try {
      final json = jsonDecode(response.body);
      if (json is Map && json['errors'] is List) {
        return (json['errors'] as List).join(' / ');
      }
    } on FormatException {
      // JSON でない応答
    }
    return switch (response.status) {
      401 => 'サインインが必要です。',
      403 => '操作が拒否されました。もう一度お試しください。',
      404 => '見つかりません (404)。接続先が TODO アプリのサーバーか確認してください。',
      _ => 'エラーが発生しました (${response.status})',
    };
  }
}
