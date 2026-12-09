import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../storage/local_store.dart';

/// サインイン中のユーザー
class User {
  const User(this.id, this.email);

  factory User.fromJson(Map<String, dynamic> json) => User((json['id'] as num).toInt(), json['email'] as String);

  final int id;
  final String email;
}

/// 起動時・接続時の自動サインインの結果
enum AutoSignInResult {
  /// サインインできた
  signedIn,

  /// 保存済みの認証情報がない
  noCredentials,

  /// 保存済みの認証情報ではサインインできなかった（[AuthService.autoSignInError] に理由）
  failed,
}

/// 接続先サーバー・認証 API（/api/auth）・アカウント API（/api/account）。
/// Angular 版の AuthService に、接続先とサインイン情報の端末保存を加えたもの。
class AuthService extends ChangeNotifier {
  AuthService(this.api, this.store) {
    api.onUnauthorized = _signInAgain;
  }

  final ApiClient api;
  final LocalStore store;

  User? _user;

  /// サインイン中のユーザー（未サインインなら null）
  User? get user => _user;

  String? get serverUrl => api.baseUrl;

  /// 自動サインインに失敗した理由
  String? autoSignInError;

  /// セッションが切れて再サインインもできなかったとき（サインイン画面へ移動させる）
  VoidCallback? onSessionExpired;

  Future<bool>? _signingInAgain;

  // ---- 接続先サーバー

  /// 入力された接続先を http(s)://ホスト[:ポート] の形にそろえる。正しくなければ null
  static String? normalizeServerUrl(String input) {
    var text = input.trim();
    if (text.isEmpty) {
      return null;
    }
    if (!text.contains('://')) {
      text = 'http://$text';
    }
    while (text.endsWith('/')) {
      text = text.substring(0, text.length - 1);
    }
    final uri = Uri.tryParse(text);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return null;
    }
    return text;
  }

  /// 保存済みの接続先を読み込む。未設定なら null
  Future<String?> loadSavedServer() async {
    final url = await store.loadServerUrl();
    if (url != null) {
      api.baseUrl = url;
    }
    return url;
  }

  /// 接続先に接続できるか確かめる（/api/auth/me を呼ぶ）。できなければ [ApiException]
  Future<void> checkConnection() async {
    await _loadCurrentUser();
  }

  /// 接続先を変えて接続を確かめ、成功したら端末に保存する。
  /// 別のサーバーに変えたときは、保存済みのサインイン情報を消す。
  Future<void> connect(String url) async {
    final previous = await store.loadServerUrl();
    api.baseUrl = url;
    _user = null;
    await _loadCurrentUser();
    await store.saveServerUrl(url);
    if (previous != null && previous != url) {
      await store.clearCredentials();
    }
    notifyListeners();
  }

  // ---- サインイン

  /// 保存済みのメールアドレスとパスワードでサインインする
  Future<AutoSignInResult> autoSignIn() async {
    autoSignInError = null;
    final credentials = await store.loadCredentials();
    if (credentials == null) {
      return AutoSignInResult.noCredentials;
    }
    try {
      await login(credentials.email, credentials.password);
      return AutoSignInResult.signedIn;
    } on ApiException catch (e) {
      autoSignInError = e.message;
      if (e.status == 401) {
        // パスワードが変わった・退会したなど。何度も失敗して回数制限にかからないよう消す
        await store.clearPassword();
      }
      return AutoSignInResult.failed;
    }
  }

  /// サインイン画面に初期表示するメールアドレス
  Future<String?> savedEmail() => store.loadEmail();

  /// サインイン。成功したらメールアドレスとパスワードを端末に保存する
  Future<User> login(String email, String password) async {
    final user = User.fromJson(await api.post('/api/auth/login', {'email': email, 'password': password}));
    await _signedIn(user, password);
    return user;
  }

  /// サインアウト。次回は自動でサインインしないよう、保存したパスワードを消す（メールアドレスは残す）
  Future<void> logout() async {
    try {
      await api.post('/api/auth/logout');
    } on ApiException {
      // サーバーに届かなくても端末側はサインアウトする
    }
    await store.clearPassword();
    _clear();
  }

  // ---- 新規登録

  Future<String> register(String email) async {
    final json = await api.post('/api/auth/register', {'email': email});
    return json['message'] as String;
  }

  /// メールで届いた 6 桁の確認コードとパスワードで登録を完了し、サインインする
  Future<User> activate(String email, String code, String password, String passwordConfirm) async {
    final json = await api.post('/api/auth/activate', {
      'email': email,
      'code': code,
      'password': password,
      'passwordConfirm': passwordConfirm,
    });
    final user = User.fromJson(json);
    await _signedIn(user, password);
    return user;
  }

  // ---- パスワード再設定（サインイン前）

  Future<String> requestPasswordReset(String email) async {
    final json = await api.post('/api/auth/password-reset/request', {'email': email});
    return json['message'] as String;
  }

  Future<String> checkPasswordReset(String token) async {
    final json = await api.get('/api/auth/password-reset/${Uri.encodeComponent(token)}');
    return json['email'] as String;
  }

  Future<User> resetPassword(String token, String password, String passwordConfirm) async {
    final json = await api.post('/api/auth/password-reset', {
      'token': token,
      'password': password,
      'passwordConfirm': passwordConfirm,
    });
    final user = User.fromJson(json);
    await _signedIn(user, password);
    return user;
  }

  // ---- アカウント（サインイン中）

  /// パスワード変更。成功したら保存してあるパスワードも新しいものにする
  Future<void> changePassword(String currentPassword, String newPassword, String newPasswordConfirm) async {
    await api.put('/api/account/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
      'newPasswordConfirm': newPasswordConfirm,
    });
    final user = _user;
    if (user != null) {
      await store.saveCredentials(Credentials(user.email, newPassword));
    }
  }

  Future<String> requestEmailChange(String newEmail, String currentPassword) async {
    final json = await api.put('/api/account/email', {'newEmail': newEmail, 'currentPassword': currentPassword});
    return json['message'] as String;
  }

  /// メールアドレス変更 URL の確認。変更後のアドレスを返す
  Future<String> checkEmailChange(String token) async {
    final json = await api.get('/api/account/email/confirm/${Uri.encodeComponent(token)}');
    return json['email'] as String;
  }

  /// メールアドレス変更の確定。サインイン中なら、表示と保存してあるメールアドレスを新しいものにする
  Future<String> confirmEmailChange(String token) async {
    final json = await api.post('/api/account/email/confirm', {'token': token});
    final before = _user;
    final after = await _loadCurrentUser();
    if (before != null && after != null && after.id == before.id) {
      final saved = await store.loadCredentials();
      if (saved != null && saved.email == before.email) {
        await store.saveCredentials(Credentials(after.email, saved.password));
      }
    }
    return json['email'] as String;
  }

  /// 退会。保存してあるサインイン情報もすべて消す
  Future<void> withdraw(String currentPassword) async {
    await api.post('/api/account/withdraw', {'currentPassword': currentPassword});
    await store.clearCredentials();
    _clear();
  }

  // ---- 内部処理

  Future<User?> _loadCurrentUser() async {
    final json = await api.get('/api/auth/me');
    _user = json == null ? null : User.fromJson(json as Map<String, dynamic>);
    notifyListeners();
    return _user;
  }

  Future<void> _signedIn(User user, String password) async {
    await store.saveCredentials(Credentials(user.email, password));
    _user = user;
    notifyListeners();
  }

  void _clear() {
    _user = null;
    api.clearCookies();
    notifyListeners();
  }

  /// セッション切れ（401）のとき、保存済みの認証情報でサインインし直す。同時に何件来ても 1 回だけ行う
  Future<bool> _signInAgain() {
    return _signingInAgain ??= () async {
      try {
        final result = await autoSignIn();
        if (result == AutoSignInResult.signedIn) {
          return true;
        }
        _clear();
        onSessionExpired?.call();
        return false;
      } finally {
        _signingInAgain = null;
      }
    }();
  }
}
