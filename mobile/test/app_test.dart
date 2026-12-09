import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:todo_app/api/api_client.dart';
import 'package:todo_app/app.dart';
import 'package:todo_app/auth/auth_service.dart';
import 'package:todo_app/storage/local_store.dart';
import 'package:todo_app/todo/todo.dart';

import 'fake_server.dart';

void main() {
  late FakeServer server;

  Future<void> startApp(WidgetTester tester, MemoryLocalStore store) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = ApiClient(server);
    await tester.pumpWidget(TodoApp(auth: AuthService(api, store), todos: TodoService(api)));
    await tester.pumpAndSettle();
  }

  setUp(() => server = FakeServer());

  testWidgets('初回起動: 接続先を入力 → サインイン → TODO を登録', (tester) async {
    final store = MemoryLocalStore();
    await startApp(tester, store);

    // 接続先の設定画面
    expect(find.text('接続先サーバーの設定'), findsOneWidget);
    await tester.tap(find.text('接続する'));
    await tester.pumpAndSettle();
    expect(store.serverUrl, 'http://localhost:8080');

    // サインイン画面（Angular 版と同じ項目とリンク）
    expect(find.text('パスワードを忘れた方はこちら'), findsOneWidget);
    expect(find.text('新規ユーザー登録はこちら'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'メールアドレス'), 'taro@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'パスワード'), 'password1');
    await tester.tap(find.widgetWithText(FilledButton, 'サインイン'));
    await tester.pumpAndSettle();
    expect(store.password, 'password1');

    // TODO 画面
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '牛乳を買う');
    await tester.tap(find.widgetWithText(FilledButton, '登録'));
    await tester.pumpAndSettle();
    expect(find.text('一覧 (1 件)'), findsOneWidget);
    expect(find.text('牛乳を買う'), findsOneWidget);
  });

  testWidgets('新規登録: メールアドレス → 6 桁の確認コードとパスワード → TODO 画面', (tester) async {
    final store = MemoryLocalStore(serverUrl: 'http://localhost:8080');
    await startApp(tester, store);
    await tester.tap(find.text('新規ユーザー登録はこちら'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'メールアドレス'), 'hanako@example.com');
    await tester.tap(find.widgetWithText(FilledButton, '確認コードを送信'));
    await tester.pumpAndSettle();
    expect(find.text('確認コードを入力'), findsOneWidget);

    // 数字以外は入らない。6 桁に満たなければ送らない
    await tester.enterText(find.byKey(const ValueKey('code')), '12a4');
    await tester.enterText(find.byKey(const ValueKey('password')), 'password1');
    await tester.enterText(find.byKey(const ValueKey('passwordConfirm')), 'password1');
    await tester.tap(find.widgetWithText(FilledButton, '登録を完了する'));
    await tester.pumpAndSettle();
    expect(find.text('確認コードは6桁の数字で入力してください'), findsOneWidget);
    expect(server.log, isNot(contains('POST /api/auth/activate')));

    // 間違ったコード → サーバーのエラーを表示
    await tester.enterText(find.byKey(const ValueKey('code')), '999999');
    await tester.tap(find.widgetWithText(FilledButton, '登録を完了する'));
    await tester.pumpAndSettle();
    expect(find.textContaining('確認コードが正しくないか'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('code')), server.sentCodes['hanako@example.com']!);
    await tester.tap(find.widgetWithText(FilledButton, '登録を完了する'));
    await tester.pumpAndSettle();
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    expect(store.email, 'hanako@example.com');
    expect(store.password, 'password1');
  });

  testWidgets('2 回目以降: 保存済みの認証情報で自動サインインして TODO 画面を開く', (tester) async {
    final store = MemoryLocalStore(
      serverUrl: 'http://localhost:8080',
      email: 'taro@example.com',
      password: 'password1',
    );
    await startApp(tester, store);
    expect(find.text('TODO 管理'), findsOneWidget);
    expect(find.text('一覧 (0 件)'), findsOneWidget);
  });

  testWidgets('TODO 画面: 入力中に画面をスクロールするとキーボードを閉じる', (tester) async {
    await startApp(
      tester,
      MemoryLocalStore(serverUrl: 'http://localhost:8080', email: 'taro@example.com', password: 'password1'),
    );
    final title = find.widgetWithText(TextFormField, 'タイトル *');
    await tester.tap(title);
    await tester.enterText(title, '牛乳を買う');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    // 内容が画面より短くても、ドラッグすればキーボードが閉じる
    await tester.drag(find.text('一覧 (0 件)'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('牛乳を買う'), findsOneWidget, reason: '入力した内容は残る');
  });

  testWidgets('保存済みの接続先に接続できないときは設定画面にエラーを出す', (tester) async {
    server.reachable = false;
    await startApp(tester, MemoryLocalStore(serverUrl: 'http://localhost:8080'));
    expect(find.text('接続先サーバーの設定'), findsOneWidget);
    expect(find.textContaining('に接続できません'), findsOneWidget);
  });

  testWidgets('入力チェック: 空のままサインインするとエラーを出す', (tester) async {
    await startApp(tester, MemoryLocalStore(serverUrl: 'http://localhost:8080'));
    await tester.tap(find.widgetWithText(FilledButton, 'サインイン'));
    await tester.pump();
    expect(find.text('メールアドレスは必須です'), findsOneWidget);
    expect(find.text('パスワードは必須です'), findsOneWidget);
    expect(server.log.where((l) => l.contains('login')), isEmpty);
  });
}
