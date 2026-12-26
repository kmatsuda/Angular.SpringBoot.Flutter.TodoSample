import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../routes.dart';
import '../shared/signed_in_scaffold.dart';
import '../shared/todo_images.dart';
import '../shared/ui.dart';
import '../todo/todo.dart';
import '../todo/todo_providers.dart';
import 'image_viewer_page.dart';
import 'todo_edit_page.dart';

/// TODO 一覧画面（サインイン中ユーザーの TODO だけを表示する）。
/// ナビゲーションバーの ＋ で新規追加画面、行をタップで編集画面（[TodoEditPage]）へ移る。
///
/// 一覧の状態は [todoListProvider] が持つので、この画面は State を持たない。
class TodosPage extends ConsumerWidget {
  const TodosPage({super.key});

  static final _dateFormat = DateFormat('yyyy/MM/dd HH:mm');

  /// 新規追加・編集画面を開き、保存・削除されたら一覧を読み直す
  Future<void> _openEditor(BuildContext context, WidgetRef ref, [Todo? todo]) async {
    final changed = await TodoEditPage.open(context, todo: todo);
    if (changed && context.mounted) await ref.read(todoListProvider.notifier).reload();
  }

  /// 画像を表示する。削除したら一覧を読み直す
  Future<void> _openImage(BuildContext context, WidgetRef ref, Todo todo, int imageId) async {
    final service = ref.read(todoServiceProvider);
    final deleted = await ImageViewerPage.open(
      context,
      image: ServerImage(todoId: todo.id, imageId: imageId, fit: BoxFit.contain),
      onDelete: () => service.deleteImage(todo.id, imageId),
    );
    if (deleted && context.mounted) await ref.read(todoListProvider.notifier).reload();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // watch: 一覧の状態が変わるたびに描き直す
    final todos = ref.watch(todoListProvider);
    // read: 操作を呼ぶだけなので監視しない
    Future<void> reload() => ref.read(todoListProvider.notifier).reload();

    return SignedInScaffold(
      title: 'TODO 管理',
      current: Routes.todos,
      actions: [IconButton(icon: const Icon(Icons.add), tooltip: '新規追加', onPressed: () => _openEditor(context, ref))],
      body: RefreshIndicator(
        onRefresh: reload,
        child: PageBody(
          maxWidth: 960,
          subtitle: const Text('Flutter + Spring Boot + SQLite CRUD サンプル'),
          children: [
            if (todos.error case final error?) MessageBox.alert(_errorMessage(error)),
            _buildList(context, ref, todos, reload),
          ],
        ),
      ),
    );
  }

  static String _errorMessage(Object error) => error is ApiException ? error.message : '予期しないエラーが発生しました';

  Widget _buildList(BuildContext context, WidgetRef ref, AsyncValue<List<Todo>> todos, VoidCallback reload) {
    // 読み直し中や失敗したときは、前回の一覧が入っている。一度も取得できていなければ null
    final items = todos.value ?? const <Todo>[];
    return SectionCard(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('一覧 (${items.length} 件)', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            OutlinedButton(onPressed: reload, child: const Text('再読み込み')),
          ],
        ),
        const SizedBox(height: 8),
        if (todos.isLoading && items.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('読み込み中...'))
        else if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'データがありません\n右上の ＋ から追加できます',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF999999)),
            ),
          )
        else
          for (final todo in items) _buildItem(context, ref, todo),
      ],
    );
  }

  Widget _buildItem(BuildContext context, WidgetRef ref, Todo todo) {
    return InkWell(
      key: ValueKey(todo.id),
      onTap: () => _openEditor(context, ref, todo),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
        ),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: todo.completed,
              onChanged: (_) => ref.read(todoListProvider.notifier).toggleCompleted(todo),
              semanticLabel: '「${todo.title}」を完了にする',
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    todo.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: todo.completed ? TextDecoration.lineThrough : null,
                      color: todo.completed ? const Color(0xFF999999) : null,
                    ),
                  ),
                  if (todo.description != null && todo.description!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(todo.description!, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  if (todo.imageIds.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final (index, imageId) in todo.imageIds.indexed)
                            PhotoThumbnail(
                              key: ValueKey('image-$imageId'),
                              size: 56,
                              label: '「${todo.title}」の画像 ${index + 1}',
                              onTap: () => _openImage(context, ref, todo, imageId),
                              child: ServerImage(todoId: todo.id, imageId: imageId, size: 56),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'ID: ${todo.id}　更新: ${_dateFormat.format(todo.updatedAt)}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Icon(Icons.chevron_right, color: Color(0xFF999999)),
            ),
          ],
        ),
      ),
    );
  }
}
