import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/api/api_client.dart';
import 'package:todo_app/auth/auth_service.dart';
import 'package:todo_app/shared/mail_link.dart';
import 'package:todo_app/shared/validators.dart';
import 'package:todo_app/storage/local_store.dart';
import 'package:todo_app/todo/todo.dart';

import 'fake_server.dart';

void main() {
  group('接続先 URL の整形', () {
    test('スキームを補い、末尾のスラッシュを取る', () {
      expect(AuthService.normalizeServerUrl(' localhost:8080/ '), 'http://localhost:8080');
      expect(AuthService.normalizeServerUrl('https://todo.example.com'), 'https://todo.example.com');
    });
    test('正しくない URL は null', () {
      expect(AuthService.normalizeServerUrl(''), isNull);
      expect(AuthService.normalizeServerUrl('ftp://example.com'), isNull);
    });
  });

  group('メールの URL の読み取り', () {
    test('画面のパスから用途を判断する', () {
      final link = MailLink.parse('http://localhost:4200/reset-password?token=abc_DEF-1')!;
      expect(link.kind, MailLinkKind.resetPassword);
      expect(link.token, 'abc_DEF-1');
      expect(MailLink.parse('http://localhost:4200/confirm-email?token=x')!.kind, MailLinkKind.confirmEmail);
    });
    test('トークンだけなら期待する用途とみなす', () {
      expect(MailLink.parse('abc', expected: MailLinkKind.resetPassword)!.kind, MailLinkKind.resetPassword);
      expect(MailLink.parse('abc'), isNull);
    });
    test('確認コードは 6 桁の数字', () {
      expect(codeValidator('012345'), isNull);
      expect(codeValidator(''), '確認コードは必須です');
      expect(codeValidator('12345'), '確認コードは6桁の数字で入力してください');
      expect(codeValidator('12345a'), '確認コードは6桁の数字で入力してください');
    });
    test('token が無い URL は読み取れない', () {
      expect(MailLink.parse('http://localhost:4200/reset-password'), isNull);
      expect(MailLink.parse('http://localhost:4200/activate?token=x'), isNull, reason: '新規登録は URL を使わない');
    });
  });

  group('入力チェック', () {
    test('パスワードは英字と数字を両方含む 8〜64 文字', () {
      final validate = newPasswordValidator('パスワード');
      expect(validate('password1'), isNull);
      expect(validate('password'), passwordHint);
      expect(validate('pass1'), passwordHint);
      expect(validate('パスワードpassword1'), passwordHint);
    });
    test('メールアドレスの形式', () {
      final validate = emailValidator();
      expect(validate('taro@example.com'), isNull);
      expect(validate('taro'), 'メールアドレスの形式が正しくありません');
      expect(validate(''), 'メールアドレスは必須です');
    });
  });

  group('サーバーとの通信', () {
    late FakeServer server;
    late MemoryLocalStore store;
    late AuthService auth;
    late TodoService todos;

    setUp(() async {
      server = FakeServer();
      store = MemoryLocalStore();
      final api = ApiClient(server);
      auth = AuthService(api, store);
      todos = TodoService(api);
      await auth.connect('http://localhost:8080');
    });

    test('接続できたら接続先を保存する', () {
      expect(store.serverUrl, 'http://localhost:8080');
    });

    test('接続できないときは status 0 の ApiException', () async {
      server.reachable = false;
      expect(
        () => auth.connect('http://localhost:9999'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 0)),
      );
    });

    test('サインインすると認証情報を保存し、CSRF トークンを付けて登録できる', () async {
      await auth.login('taro@example.com', 'password1');
      expect(store.email, 'taro@example.com');
      expect(store.password, 'password1');

      await todos.create(const TodoRequest(title: '牛乳を買う', description: null, completed: false));
      expect((await todos.list()).single.title, '牛乳を買う');
      // サインインで CSRF トークンが作り直されるので、登録の前に取り直している
      expect(server.log, containsAllInOrder(['POST /api/auth/login', 'GET /api/auth/me', 'POST /api/todos']));
    });

    test('確認コードで登録を完了すると、サインインして認証情報を保存する', () async {
      await auth.register('hanako@example.com');
      final code = server.sentCodes['hanako@example.com']!;
      expect(code, matches(RegExp(r'^\d{6}$')));

      await expectLater(
        auth.activate('hanako@example.com', '999999', 'password1', 'password1'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 400)),
      );
      expect(store.password, isNull);

      await auth.activate('hanako@example.com', code, 'password1', 'password1');
      expect(auth.user?.email, 'hanako@example.com');
      expect(store.email, 'hanako@example.com');
      expect(store.password, 'password1');
      await todos.create(const TodoRequest(title: '登録後の TODO', description: null, completed: false));
    });

    test('サインインに失敗したら保存しない', () async {
      await expectLater(
        auth.login('taro@example.com', 'wrong'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'メールアドレスまたはパスワードが正しくありません')),
      );
      expect(store.password, isNull);
    });

    test('セッションが切れたら保存済みの認証情報でサインインし直して、やり直す', () async {
      await auth.login('taro@example.com', 'password1');
      server.expireSession();
      expect(await todos.list(), isEmpty);
      expect(auth.user?.email, 'taro@example.com');
    });

    test('再サインインできなければ onSessionExpired を呼ぶ', () async {
      await auth.login('taro@example.com', 'password1');
      var expired = false;
      auth.onSessionExpired = () => expired = true;
      server.passwords['taro@example.com'] = 'changed99';
      server.expireSession();
      await expectLater(todos.list(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
      expect(expired, isTrue);
      expect(auth.user, isNull);
      expect(store.password, isNull, reason: '使えないパスワードは消す');
      expect(store.email, 'taro@example.com');
    });

    test('サインアウトするとパスワードだけを消す', () async {
      await auth.login('taro@example.com', 'password1');
      await auth.logout();
      expect(store.email, 'taro@example.com');
      expect(store.password, isNull);
      expect(await auth.autoSignIn(), AutoSignInResult.noCredentials);
    });

    test('別のサーバーに接続し直すと認証情報を消す', () async {
      await auth.login('taro@example.com', 'password1');
      await auth.connect('http://192.168.0.10:8080');
      expect(store.email, isNull);
      expect(store.password, isNull);
    });
  });
}
