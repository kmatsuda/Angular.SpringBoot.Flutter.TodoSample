import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:todo_app/api/api_client.dart';
import 'package:todo_app/app.dart';
import 'package:todo_app/auth/auth_service.dart';
import 'package:todo_app/storage/local_store.dart';
import 'package:todo_app/todo/todo.dart';

import 'fake_photo_picker.dart';
import 'fake_server.dart';

void main() {
  late FakeServer server;
  late FakePhotoPicker photos;

  Future<void> startApp(WidgetTester tester, MemoryLocalStore store) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = ApiClient(server);
    await tester.pumpWidget(TodoApp(auth: AuthService(api, store), todos: TodoService(api), photos: photos));
    await tester.pumpAndSettle();
  }

  setUp(() {
    server = FakeServer();
    photos = FakePhotoPicker();
  });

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

    // TODO 一覧 → ＋ で新規追加画面 → 保存で一覧に戻る
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    expect(find.text('TODO 新規追加'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '牛乳を買う');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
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

  Future<void> signedIn(WidgetTester tester) => startApp(
    tester,
    MemoryLocalStore(serverUrl: 'http://localhost:8080', email: 'taro@example.com', password: 'password1'),
  );

  Future<void> addTodo(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), title);
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
  }

  testWidgets('新規追加画面: 入力中に画面をスクロールするとキーボードを閉じる', (tester) async {
    await signedIn(tester);
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    final title = find.widgetWithText(TextFormField, 'タイトル *');
    await tester.tap(title);
    await tester.enterText(title, '牛乳を買う');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    // 内容が画面より短くても、ドラッグすればキーボードが閉じる
    await tester.drag(find.text('新規追加'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('牛乳を買う'), findsOneWidget, reason: '入力した内容は残る');
  });

  testWidgets('新規追加画面: キャンセルは確認してから保存せずに一覧へ戻る', (tester) async {
    await signedIn(tester);
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '牛乳を買う');

    // 確認でキャンセルすると画面に残る
    await tester.tap(find.widgetWithText(OutlinedButton, 'キャンセル'));
    await tester.pumpAndSettle();
    expect(find.textContaining('保存せずに一覧に戻りますか'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('キャンセル')));
    await tester.pumpAndSettle();
    expect(find.text('TODO 新規追加'), findsOneWidget);

    // 破棄して戻る
    await tester.tap(find.widgetWithText(OutlinedButton, 'キャンセル'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('破棄して戻る'));
    await tester.pumpAndSettle();
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    expect(server.todos, isEmpty);
  });

  testWidgets('編集画面: タップで開いて保存すると一覧に反映される', (tester) async {
    await signedIn(tester);
    await addTodo(tester, '牛乳を買う');

    await tester.tap(find.text('牛乳を買う'));
    await tester.pumpAndSettle();
    expect(find.text('TODO 編集'), findsOneWidget);
    expect(find.text('編集 (ID: 1)'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '豆乳を買う');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(find.text('一覧 (1 件)'), findsOneWidget);
    expect(find.text('豆乳を買う'), findsOneWidget);
    expect(server.log, contains('PUT /api/todos/1'));
  });

  testWidgets('編集画面: キャンセルは確認してから変更せずに一覧へ戻る', (tester) async {
    await signedIn(tester);
    await addTodo(tester, '牛乳を買う');

    await tester.tap(find.text('牛乳を買う'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '豆乳を買う');
    await tester.tap(find.widgetWithText(OutlinedButton, 'キャンセル'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('破棄して戻る'));
    await tester.pumpAndSettle();
    expect(find.text('牛乳を買う'), findsOneWidget);
    expect(server.log, isNot(contains('PUT /api/todos/1')));
  });

  testWidgets('編集画面: 削除は確認してから削除して一覧へ戻る', (tester) async {
    await signedIn(tester);
    await addTodo(tester, '牛乳を買う');

    await tester.tap(find.text('牛乳を買う'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '削除'));
    await tester.pumpAndSettle();
    expect(find.text('「牛乳を買う」を削除しますか？'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('削除')));
    await tester.pumpAndSettle();
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    expect(server.todos, isEmpty);
  });

  /// カメラボタン → アルバム / カメラを選ぶ
  Future<void> addImagesFrom(WidgetTester tester, String source) async {
    await tester.tap(find.byTooltip('画像を追加'));
    await tester.pumpAndSettle();
    expect(find.text('画像を追加'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, source));
    await tester.pumpAndSettle();
  }

  bool cameraButtonEnabled(WidgetTester tester) =>
      tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.photo_camera_outlined)).onPressed != null;

  testWidgets('画像: アルバムから選んで保存すると送信され、一覧にサムネイルが出る', (tester) async {
    await signedIn(tester);
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '写真付き');

    photos.albumPhotos = 2;
    await addImagesFrom(tester, 'アルバム');
    expect(photos.albumLimits, [3], reason: '3 枚まで選べる');
    expect(find.text('画像 (2 / 3)'), findsOneWidget);
    expect(server.images, isEmpty, reason: '保存するまでは送らない');

    // もう一度アルバムを開くと、残りの 1 枚までしか選べない
    photos.albumPhotos = 5;
    await addImagesFrom(tester, 'アルバム');
    expect(photos.albumLimits, [3, 1]);
    expect(find.text('画像 (3 / 3)'), findsOneWidget);
    expect(cameraButtonEnabled(tester), isFalse, reason: '3 枚になったら追加できない');

    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(server.images, hasLength(3));
    expect(server.todos.single['imageIds'], hasLength(3));
    expect(find.text('一覧 (1 件)'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('「写真付き」の画像')), findsNWidgets(3));
  });

  testWidgets('画像: カメラは撮るたびに開き直し、3 枚で終わる', (tester) async {
    await signedIn(tester);
    await addTodo(tester, '撮影');
    await tester.tap(find.text('撮影'));
    await tester.pumpAndSettle();

    // 撮らずに閉じたらそこで終わり
    photos.cameraShots = 1;
    await addImagesFrom(tester, 'カメラ');
    expect(photos.cameraOpened, 2);
    expect(find.text('画像 (1 / 3)'), findsOneWidget);

    // 上限に達したらカメラを開かない
    photos.cameraShots = 10;
    await addImagesFrom(tester, 'カメラ');
    expect(photos.cameraOpened, 4);
    expect(find.text('画像 (3 / 3)'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(server.todos.single['imageIds'], hasLength(3));
  });

  testWidgets('画像: 編集画面でサムネイルを開いて削除（いいえ / はい）。保存で反映する', (tester) async {
    await signedIn(tester);
    photos.albumPhotos = 2;
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '写真付き');
    await addImagesFrom(tester, 'アルバム');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('写真付き'));
    await tester.pumpAndSettle();
    expect(find.text('画像 (2 / 3)'), findsOneWidget);

    // サムネイルをタップ → 画像の画面。削除ボタンはナビゲーションバー
    await tester.tap(find.bySemanticsLabel('画像 1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('削除'), findsOneWidget);

    // いいえ → 削除しない
    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    expect(find.text('この画像を削除しますか？'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'いいえ'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('削除'), findsOneWidget, reason: '画像の画面のまま');

    // はい → 削除して編集画面へ戻る（サーバーには保存で反映）
    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'はい'));
    await tester.pumpAndSettle();
    expect(find.text('画像 (1 / 3)'), findsOneWidget);
    expect(server.images, hasLength(2));

    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(server.images, hasLength(1));
    expect(find.bySemanticsLabel(RegExp('「写真付き」の画像')), findsOneWidget);
  });

  testWidgets('画像: 一覧のサムネイルを開いて削除（いいえ / はい）', (tester) async {
    await signedIn(tester);
    photos.albumPhotos = 2;
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル *'), '写真付き');
    await addImagesFrom(tester, 'アルバム');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('「写真付き」の画像 2'));
    await tester.pumpAndSettle();
    expect(find.text('TODO 編集'), findsNothing, reason: 'サムネイルのタップでは編集画面を開かない');

    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'いいえ'));
    await tester.pumpAndSettle();
    expect(server.images, hasLength(2));

    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'はい'));
    await tester.pumpAndSettle();
    expect(server.images, hasLength(1), reason: '一覧からはすぐに削除する');
    expect(find.text('一覧 (1 件)'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('「写真付き」の画像')), findsOneWidget);
  });

  Finder tab(String label) => find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

  int listRequests() => server.log.where((l) => l == 'GET /api/todos').length;

  testWidgets('タブ: TODO 一覧とアカウント設定を切り替えても、入力中の内容が残り、一覧を読み直さない', (tester) async {
    await signedIn(tester);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
    expect(listRequests(), 1);

    await tester.tap(tab('アカウント設定'));
    await tester.pumpAndSettle();
    expect(find.text('メールアドレスの変更'), findsOneWidget);
    expect(find.text('一覧 (0 件)'), findsNothing);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);

    final newEmail = find.widgetWithText(TextFormField, '新しいメールアドレス');
    await tester.tap(newEmail);
    await tester.enterText(newEmail, 'new@example.com');
    await tester.tap(tab('TODO 一覧'));
    await tester.pumpAndSettle();
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'キーボードを残さない');

    await tester.tap(tab('アカウント設定'));
    await tester.pumpAndSettle();
    expect(find.text('new@example.com'), findsOneWidget);
    expect(listRequests(), 1);
  });

  testWidgets('タブ: スクロール位置はタブごとに別々', (tester) async {
    await signedIn(tester);
    tester.view.physicalSize = const Size(1170, 1200); // どちらのタブもスクロールできる高さ
    await tester.tap(tab('アカウント設定'));
    await tester.pumpAndSettle();
    double offset() => tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
    await tester.drag(find.text('メールアドレスの変更'), const Offset(0, -150));
    await tester.pumpAndSettle();
    final scrolled = offset();
    expect(scrolled, greaterThan(0));

    await tester.tap(tab('TODO 一覧'));
    await tester.pumpAndSettle();
    expect(offset(), 0);
    await tester.tap(tab('アカウント設定'));
    await tester.pumpAndSettle();
    expect(offset(), scrolled);
  });

  testWidgets('タブ: メニューからも切り替えられ、パスワード変更画面にはタブバーを出さない', (tester) async {
    await signedIn(tester);
    Future<void> openMenu(String label) async {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, label));
      await tester.pumpAndSettle();
    }

    await openMenu('アカウント設定');
    expect(find.text('メールアドレスの変更'), findsOneWidget);
    expect(find.byType(Drawer), findsNothing);
    await openMenu('TODO');
    expect(find.text('一覧 (0 件)'), findsOneWidget);
    expect(listRequests(), 1, reason: '画面を作り直さない');

    await openMenu('パスワード変更');
    expect(find.byType(NavigationBar), findsNothing);
    await openMenu('アカウント設定');
    expect(find.text('メールアドレスの変更'), findsOneWidget);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
  });

  testWidgets('タブ: 新規追加画面はタブバーごと覆う', (tester) async {
    await signedIn(tester);
    await tester.tap(find.byTooltip('新規追加'));
    await tester.pumpAndSettle();
    expect(find.text('TODO 新規追加'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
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
