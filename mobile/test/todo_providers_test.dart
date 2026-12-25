import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/api/api_client.dart';
import 'package:todo_app/todo/todo.dart';
import 'package:todo_app/todo/todo_providers.dart';

/// 通信せずに、一覧の取得を成功・失敗・待機させられる TodoService
class FakeTodoService implements TodoService {
  List<Todo> items = [_todo(1, '牛乳を買う')];
  ApiException? error;
  int listCalls = 0;

  /// 設定すると、完了するまで list を待たせる
  Completer<void>? gate;

  @override
  Future<List<Todo>> list() async {
    listCalls++;
    await gate?.future;
    if (error case final e?) throw e;
    return [...items];
  }

  @override
  Future<Todo> update(int id, TodoRequest request) async {
    if (error case final e?) throw e;
    final updated = _todo(id, request.title, completed: request.completed);
    items = [for (final t in items) t.id == id ? updated : t];
    return updated;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Todo _todo(int id, String title, {bool completed = false}) => Todo(
  id: id,
  title: title,
  description: null,
  completed: completed,
  createdAt: DateTime(2026, 12, 9),
  updatedAt: DateTime(2026, 12, 9),
);

void main() {
  late FakeTodoService service;
  late ProviderContainer container;

  setUp(() {
    service = FakeTodoService();
    // 画面なしでも、本物の代わりに偽物を渡してプロバイダーだけを試せる
    container = ProviderContainer.test(overrides: [todoServiceProvider.overrideWithValue(service)]);
  });

  /// 画面の代わりに監視する（autoDispose なので、監視していないと破棄される）
  ProviderSubscription<AsyncValue<List<Todo>>> listen() => container.listen(todoListProvider, (_, _) {});

  test('監視すると読み込み中になり、取得した一覧が入る', () async {
    final sub = listen();
    expect(sub.read().isLoading, isTrue);
    expect(sub.read().value, isNull);

    await container.read(todoListProvider.future);
    expect(sub.read().isLoading, isFalse);
    expect(sub.read().value!.single.title, '牛乳を買う');
  });

  test('最初の取得に失敗したらエラーになり、自動ではやり直さない', () async {
    service.error = ApiException(500, 'サーバーエラー');
    final sub = listen();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sub.read().error, isA<ApiException>());
    expect(sub.read().isLoading, isFalse);
    expect(service.listCalls, 1);
  });

  test('読み直しに失敗しても前回の一覧を残し、次に成功したらエラーを消す', () async {
    final sub = listen();
    await container.read(todoListProvider.future);
    final notifier = container.read(todoListProvider.notifier);

    service.error = ApiException(500, 'サーバーエラー');
    await notifier.reload();
    expect(sub.read().error, isA<ApiException>());
    expect(sub.read().value, hasLength(1));

    service.error = null;
    await notifier.reload();
    expect(sub.read().error, isNull);
    expect(sub.read().value, hasLength(1));
  });

  test('完了を切り替えると、更新してから一覧を読み直す', () async {
    final sub = listen();
    final before = await container.read(todoListProvider.future);
    await container.read(todoListProvider.notifier).toggleCompleted(before.single);
    expect(sub.read().value!.single.completed, isTrue);
    expect(service.listCalls, 2);
  });

  test('読み直しの途中で画面が閉じられてもエラーにならず、次に開くと取得し直す', () async {
    final sub = listen();
    await container.read(todoListProvider.future);

    service.gate = Completer<void>();
    final reloading = container.read(todoListProvider.notifier).reload();
    sub.close();
    await container.pump(); // 監視が無くなったので破棄される
    service.gate!.complete();
    await reloading;

    expect(listen().read().value, isNull, reason: '前の一覧は残っていない');
  });
}
