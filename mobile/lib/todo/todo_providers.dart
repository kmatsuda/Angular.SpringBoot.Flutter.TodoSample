import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'todo.dart';

/// TODO の API。実体は [ProviderScope] の overrides で渡す（app.dart の TodoApp を参照）
final todoServiceProvider = Provider<TodoService>(
  (ref) => throw UnimplementedError('todoServiceProvider を ProviderScope で上書きしてください'),
);

/// サインイン中ユーザーの TODO 一覧。
///
/// - autoDispose: 一覧画面が無くなると破棄する（サインアウト後、別のユーザーに前の一覧を見せない）
/// - retry: Riverpod 3 は取得に失敗すると自動でやり直すが、ここではすぐにエラーを出して「再読み込み」に任せる
final todoListProvider = AsyncNotifierProvider.autoDispose<TodoListNotifier, List<Todo>>(
  TodoListNotifier.new,
  retry: (_, _) => null,
);

/// TODO 一覧の状態（読み込み中・データ・エラー）と、一覧画面からの操作
class TodoListNotifier extends AsyncNotifier<List<Todo>> {
  TodoService get _service => ref.read(todoServiceProvider);

  /// 最初の読み込み。画面が初めて watch したときに呼ばれる（initState での読み込みに相当）
  @override
  Future<List<Todo>> build() => ref.watch(todoServiceProvider).list();

  /// 読み直す。読み込み中や失敗したときも、前回の一覧は state.value に残る
  Future<void> reload() => _run(_service.list);

  /// 完了チェックを切り替えて、一覧を読み直す
  Future<void> toggleCompleted(Todo todo) => _run(() async {
    final service = _service;
    await service.update(
      todo.id,
      TodoRequest(title: todo.title, description: todo.description, completed: !todo.completed),
    );
    return service.list();
  });

  /// [action] の結果（成功なら新しい一覧、失敗ならエラー）を state に入れる
  Future<void> _run(Future<List<Todo>> Function() action) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(action);
    // 待っている間に画面が閉じられ、破棄されていたら何もしない（State の mounted に相当）
    if (!ref.mounted) return;
    state = result;
  }
}
