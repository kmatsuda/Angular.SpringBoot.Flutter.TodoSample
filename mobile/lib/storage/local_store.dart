import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// サインインに使うユーザー ID（メールアドレス）とパスワード
class Credentials {
  const Credentials(this.email, this.password);

  final String email;
  final String password;
}

/// 端末に保存する情報（接続先サーバー・サインイン情報）
abstract class LocalStore {
  Future<String?> loadServerUrl();

  Future<void> saveServerUrl(String url);

  /// メールアドレスとパスワードが両方そろっているときだけ返す
  Future<Credentials?> loadCredentials();

  /// サインイン画面の初期表示用（パスワードを消した後も残る）
  Future<String?> loadEmail();

  Future<void> saveCredentials(Credentials credentials);

  /// サインアウトしたときなど。メールアドレスは残す
  Future<void> clearPassword();

  /// 退会・接続先の変更など。メールアドレスもパスワードも消す
  Future<void> clearCredentials();
}

/// 実機用の保存先。
/// 接続先は SharedPreferences（平文）、メールアドレスとパスワードは
/// FlutterSecureStorage（iOS / macOS はキーチェーン、Android は暗号化して保存）に置く。
class DeviceLocalStore implements LocalStore {
  static const _serverUrlKey = 'serverUrl';
  static const _emailKey = 'email';
  static const _passwordKey = 'password';

  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  @override
  Future<String?> loadServerUrl() => _prefs.getString(_serverUrlKey);

  @override
  Future<void> saveServerUrl(String url) => _prefs.setString(_serverUrlKey, url);

  @override
  Future<Credentials?> loadCredentials() async {
    final email = await _secure.read(key: _emailKey);
    final password = await _secure.read(key: _passwordKey);
    if (email == null || password == null) {
      return null;
    }
    return Credentials(email, password);
  }

  @override
  Future<String?> loadEmail() => _secure.read(key: _emailKey);

  @override
  Future<void> saveCredentials(Credentials credentials) async {
    await _secure.write(key: _emailKey, value: credentials.email);
    await _secure.write(key: _passwordKey, value: credentials.password);
  }

  @override
  Future<void> clearPassword() => _secure.delete(key: _passwordKey);

  @override
  Future<void> clearCredentials() async {
    await _secure.delete(key: _emailKey);
    await _secure.delete(key: _passwordKey);
  }
}

/// メモリ上の保存先（テスト用）
class MemoryLocalStore implements LocalStore {
  MemoryLocalStore({this.serverUrl, this.email, this.password});

  String? serverUrl;
  String? email;
  String? password;

  @override
  Future<String?> loadServerUrl() async => serverUrl;

  @override
  Future<void> saveServerUrl(String url) async => serverUrl = url;

  @override
  Future<Credentials?> loadCredentials() async =>
      email != null && password != null ? Credentials(email!, password!) : null;

  @override
  Future<String?> loadEmail() async => email;

  @override
  Future<void> saveCredentials(Credentials credentials) async {
    email = credentials.email;
    password = credentials.password;
  }

  @override
  Future<void> clearPassword() async => password = null;

  @override
  Future<void> clearCredentials() async {
    email = null;
    password = null;
  }
}
